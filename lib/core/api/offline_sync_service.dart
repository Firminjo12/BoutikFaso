import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../modules/products/controllers/products_controller.dart';
import '../../modules/sales/controllers/sales_controller.dart';
import 'api_client.dart';
import 'remote_data_controller.dart';

/// Opération refusée par le serveur, avec le motif à afficher.
class SyncRefused implements Exception {
  const SyncRefused(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Durable outbox for mutations created while the API is unreachable.
class OfflineSyncService extends GetxService with WidgetsBindingObserver {
  final pendingCount = 0.obs;
  final pendingOperations = <Map<String, dynamic>>[].obs;

  /// Opérations confirmées par le dernier envoi qui en contenait.
  final confirmedOperations = <Map<String, dynamic>>[].obs;

  /// Serveur injoignable : seules les données de l’appareil sont disponibles.
  final offline = false.obs;
  final conflicts = 0.obs;
  final syncing = false.obs;
  final lastSyncAt = Rxn<DateTime>();

  /// Dernière écriture des opérations sur l’appareil (copie locale).
  final lastLocalSaveAt = Rxn<DateTime>();
  final lastError = ''.obs;
  final ApiClient _api = ApiClient.instance;
  Timer? _retryTimer;

  /// Envoi simulé du mode local, voir [synchronize].
  Timer? _demoTimer;
  static const demoDuration = Duration(seconds: 4);
  static const _noAnswer = 'Le serveur ne répond pas. Rien n’est perdu.';
  String? _restoredScope;
  String? _deviceId;
  bool _running = false;
  bool _syncRequested = false;

  /// L’envoi en attente vient de l’utilisateur : son avancement s’affiche.
  bool _manualRequested = false;
  Future<void> _queueLock = Future<void>.value();

  /// Opérations dont l’effet est déjà présent dans les contrôleurs. Elles ne
  /// doivent pas être rejouées tant que l’état en mémoire n’est pas rechargé.
  final appliedInMemory = <String>{};

  /// Sérialise les lectures/écritures de la file locale. Sans ce verrou,
  /// une opération ajoutée pendant un envoi pouvait être écrasée.
  Future<T> _withQueueLock<T>(Future<T> Function() action) async {
    final previous = _queueLock;
    final release = Completer<void>();
    _queueLock = release.future;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
    }
  }

  Future<String> _scopeKey(String merchant) async {
    final account = await _api.accountId;
    if (account == null || account.isEmpty) {
      throw StateError('Le compte local n’est pas encore identifié.');
    }
    return '$account.$merchant';
  }

  Future<String> _queueKey(String merchant) async =>
      'boutik_faso.sync.queue.${await _scopeKey(merchant)}';

  Future<String> _lastSyncKey(String merchant) async =>
      'boutik_faso.sync.last.${await _scopeKey(merchant)}';

  Future<String> _localSaveKey(String merchant) async =>
      'boutik_faso.sync.saved.${await _scopeKey(merchant)}';

  Future<void> _saveLastSync(String merchant) async {
    final now = DateTime.now();
    lastSyncAt.value = now;
    await _api.storage.write(
      key: await _lastSyncKey(merchant),
      value: now.toIso8601String(),
    );
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    unawaited(restorePendingOperations());
    _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(syncNow());
    });
  }

  /// Recharge la file persistée après une ouverture de session locale.
  Future<void> restorePendingOperations() async {
    final merchant = await _api.merchantId;
    if (merchant == null || merchant.isEmpty) return;
    try {
      await _readQueue(merchant);
      final scope = await _scopeKey(merchant);
      if (scope == _restoredScope) return;
      _restoredScope = scope;
      lastError.value = '';
      confirmedOperations.clear();
      lastSyncAt.value = DateTime.tryParse(
        await _api.storage.read(key: await _lastSyncKey(merchant)) ?? '',
      );
      lastLocalSaveAt.value = DateTime.tryParse(
        await _api.storage.read(key: await _localSaveKey(merchant)) ?? '',
      );
    } catch (_) {
      // La session peut ne pas être initialisée au démarrage du service.
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    _demoTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(syncNow());
  }

  void _publishQueue(List<Map<String, dynamic>> stored) {
    final queue = stored
        .where((item) => item['status'] != confirmedStatus)
        .toList();
    pendingOperations.assignAll(queue);
    pendingCount.value = queue.length;
    conflicts.value = queue
        .where(
          (item) =>
              item['status'] == 'conflict' || item['status'] == 'rejected',
        )
        .length;
  }

  Future<List<Map<String, dynamic>>> _readQueue(String merchant) async {
    final raw = await _api.storage.read(key: await _queueKey(merchant));
    if (raw == null || raw.isEmpty) {
      _publishQueue(const []);
      return [];
    }
    try {
      final rows = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      _publishQueue(rows);
      return rows;
    } catch (_) {
      lastError.value = 'La file locale est illisible.';
      _publishQueue(const []);
      return [];
    }
  }

  Future<void> _writeQueue(
    String merchant,
    List<Map<String, dynamic>> queue,
  ) async {
    await _api.storage.write(
      key: await _queueKey(merchant),
      value: jsonEncode(queue),
    );
    final now = DateTime.now();
    lastLocalSaveAt.value = now;
    await _api.storage.write(
      key: await _localSaveKey(merchant),
      value: now.toIso8601String(),
    );
    _publishQueue(queue);
  }

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String createOperationId() => _uuid();

  /// Identifiant d’appareil partagé entre les appels directs et la file de
  /// synchronisation. Same device id = même idempotence côté serveur.
  Future<String> deviceId() async {
    _deviceId ??= await _api.storage.read(key: 'boutik_faso.sync.device_id');
    _deviceId ??= _uuid();
    await _api.storage.write(
      key: 'boutik_faso.sync.device_id',
      value: _deviceId!,
    );
    return _deviceId!;
  }

  String idempotencyKeyFor(String operationId) => 'bf-$operationId';

  Future<String> enqueue(
    String operationType,
    Map<String, dynamic> payload, {
    String? operationId,
    DateTime? occurredAt,
    DateTime? clientUpdatedAt,
  }) async {
    final merchant = await _api.merchantId;
    if (merchant == null || merchant.isEmpty) {
      throw StateError('Aucune boutique active.');
    }
    final id = operationId ?? _uuid();
    // L’écran a déjà été mis à jour par l’appelant (ou va l’être) : on marque
    // l’opération avant l’écriture pour qu’aucun rechargement ne la rejoue.
    appliedInMemory.add(id);
    await _withQueueLock(() async {
      final queue = await _readQueue(merchant);
      if (!queue.any((item) => item['operation_id'] == id)) {
        queue.add({
          'operation_id': id,
          'idempotency_key': idempotencyKeyFor(id),
          'operation_type': operationType,
          'payload': payload,
          'occurred_at': (occurredAt ?? DateTime.now())
              .toUtc()
              .toIso8601String(),
          if (clientUpdatedAt != null)
            'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
          'status': 'pending',
        });
        await _writeQueue(merchant, queue);
      }
    });
    unawaited(syncNow());
    return id;
  }

  /// Envoie une opération tout de suite, ou la met en file sans Internet.
  ///
  /// La même clé sert aux deux chemins : si la réponse s’est perdue, le renvoi
  /// ne crée pas de doublon. L’identifiant rendu est celui de l’objet créé.
  Future<({String id, bool queued})> send(
    String operationType,
    Map<String, dynamic> payload, {
    String? operationId,
    DateTime? occurredAt,
  }) async {
    final id = operationId ?? _uuid();
    Future<({String id, bool queued})> queue() async {
      await enqueue(
        operationType,
        payload,
        operationId: id,
        occurredAt: occurredAt,
      );
      return (id: id, queued: true);
    }

    // Garder l’ordre : l’opération peut citer un objet encore en file.
    if (ApiClient.localOnlyMode ||
        pendingOperations.any((item) => item['status'] == 'pending')) {
      return queue();
    }
    final Map<String, dynamic>? data;
    try {
      data = (await _api.dio.post<Map<String, dynamic>>(
        '/sync/push',
        data: {
          'device_id': await deviceId(),
          'operations': [
            {
              'operation_id': id,
              'idempotency_key': idempotencyKeyFor(id),
              'operation_type': operationType,
              'payload': payload,
              'occurred_at': (occurredAt ?? DateTime.now())
                  .toUtc()
                  .toIso8601String(),
            },
          ],
        },
      )).data;
    } on DioException catch (error) {
      if (error.response == null) return queue();
      throw SyncRefused(ApiClient.messageOf(error));
    }
    final result = (data?['results'] as List?)?.firstOrNull as Map?;
    if (result?['status'] != 'applied' && result?['status'] != 'duplicate') {
      throw SyncRefused(
        result?['message']?.toString() ?? 'Opération refusée par le serveur.',
      );
    }
    return (id: result!['entity_id']?.toString() ?? id, queued: false);
  }

  /// Abandonne une opération refusée : elle ne sera plus envoyée.
  Future<void> discard(String operationId) async {
    final merchant = await _api.merchantId;
    if (merchant == null || merchant.isEmpty) return;
    await _withQueueLock(() async {
      final queue = await _readQueue(merchant);
      queue.removeWhere(
        (item) =>
            item['operation_id'] == operationId && item['status'] != 'pending',
      );
      await _writeQueue(merchant, queue);
    });
    // L’écran reprend les données du serveur, sans cette opération.
    if (Get.isRegistered<RemoteDataController>()) {
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  /// État d’une opération confirmée par l’envoi simulé. Elle reste stockée :
  /// sans serveur, la file est la seule copie des données.
  static const confirmedStatus = 'confirmed';

  /// Synchronisation demandée par l’utilisateur. Sans serveur configuré, le
  /// retour d’Internet est simulé comme dans la maquette.
  Future<void> synchronize() async {
    if (!ApiClient.localOnlyMode) {
      await (conflicts.value > 0 ? retryBlocked() : syncNow(manual: true));
      return;
    }
    if (syncing.value) return;
    syncing.value = true;
    lastError.value = '';
    _demoTimer = Timer(demoDuration, () => unawaited(_confirmDemo()));
  }

  void simulateNetworkError() {
    if (!ApiClient.localOnlyMode || !syncing.value) return;
    _demoTimer?.cancel();
    syncing.value = false;
    offline.value = true;
    lastError.value = _noAnswer;
  }

  Future<void> _confirmDemo() async {
    try {
      final merchant = await _api.merchantId;
      if (merchant == null || merchant.isEmpty) return;
      await _withQueueLock(() async {
        final queue = await _readQueue(merchant);
        final confirmed = queue
            .where((item) => item['status'] != confirmedStatus)
            .toList();
        for (final item in confirmed) {
          item['status'] = confirmedStatus;
        }
        await _writeQueue(merchant, queue);
        confirmedOperations.assignAll(confirmed);
      });
      if (Get.isRegistered<SalesController>()) {
        final sales = Get.find<SalesController>().sales;
        sales.assignAll([
          for (final sale in sales) sale.copyWith(pending: false),
        ]);
      }
      await _saveLastSync(merchant);
      offline.value = false;
    } finally {
      syncing.value = false;
    }
  }

  static bool _isDelete(Map<String, dynamic> operation) =>
      operation['operation_type'].toString().endsWith('.delete');

  /// Envoie une suppression par son endpoint REST : `/sync/push` n’accepte
  /// aucun type de suppression et refuserait le lot entier.
  /// Renvoie `true` si la suppression est confirmée.
  Future<bool> _pushDelete(
    String merchant,
    Map<String, dynamic> operation,
  ) async {
    final payload = (operation['payload'] as Map).cast<String, dynamic>();
    final (collection, entityId) = switch (operation['operation_type']) {
      'product.delete' => ('products', payload['product_id']),
      'client.delete' => ('clients', payload['client_id']),
      'expense.delete' => ('expenses', payload['expense_id']),
      'category.delete' => ('categories', payload['category_id']),
      _ => throw StateError('Suppression inconnue.'),
    };
    String? status;
    String? message;
    // Sans identifiant, l’élément n’a jamais existé côté serveur.
    if (entityId != null) {
      try {
        await _api.dio.delete<void>(
          '/merchants/$merchant/$collection/$entityId',
        );
      } on DioException catch (error) {
        final code = error.response?.statusCode;
        // Panne réseau, session expirée ou erreur serveur : on réessaiera.
        if (code == null || code == 401 || code >= 500) rethrow;
        if (code != 404) {
          final details = error.response?.data;
          status = code == 409 ? 'conflict' : 'rejected';
          message = details is Map && details['detail'] != null
              ? details['detail'].toString()
              : 'Suppression refusée par le serveur.';
        }
      }
    }
    return _withQueueLock(() async {
      final latest = await _readQueue(merchant);
      final index = latest.indexWhere(
        (row) => row['operation_id'] == operation['operation_id'],
      );
      if (index == -1) return false;
      // La création est encore bloquée : garder la suppression après elle,
      // sinon une nouvelle tentative recréerait l’élément supprimé.
      if (status == null &&
          latest.any((row) => row['operation_id'] == entityId)) {
        status = 'conflict';
        message = 'La création de cet élément n’est pas encore synchronisée.';
      }
      if (status == null) {
        latest.removeAt(index);
      } else {
        latest[index]['status'] = status;
        latest[index]['message'] = message;
      }
      await _writeQueue(merchant, latest);
      return status == null;
    });
  }

  Future<void> syncNow({bool manual = false}) async {
    if (ApiClient.localOnlyMode) return;
    if (_running) {
      _syncRequested = true;
      if (manual) _manualRequested = syncing.value = true;
      return;
    }
    _running = true;
    // Hors ligne, les essais automatiques ne doivent pas faire clignoter l’état.
    syncing.value = manual || !offline.value;
    final confirmed = <Map<String, dynamic>>[];
    try {
      final merchant = await _api.merchantId;
      if (merchant == null || merchant.isEmpty) return;
      final account = await _api.accountId;
      if (account == null || account.isEmpty) return;
      lastError.value = '';
      _api.selectMerchant(merchant);
      var serverChanged = false;
      final device = await deviceId();

      while (true) {
        final batch = await _withQueueLock(() async {
          final queue = await _readQueue(merchant);
          final pending = queue
              .where((item) => item['status'] == 'pending')
              .toList();
          // Conserver l’ordre : une suppression part seule, après les
          // opérations qui la précèdent.
          if (pending.isNotEmpty && _isDelete(pending.first)) {
            return [pending.first];
          }
          return pending
              .takeWhile((item) => !_isDelete(item))
              .take(500)
              .toList();
        });
        if (batch.isEmpty) break;
        if (_isDelete(batch.first)) {
          if (await _pushDelete(merchant, batch.first)) {
            confirmed.add(batch.first);
          }
          serverChanged = true;
          continue;
        }

        final response = await _api.dio.post<Map<String, dynamic>>(
          '/sync/push',
          data: {
            'device_id': device,
            'operations': batch.map((item) {
              return {
                for (final entry in item.entries)
                  if (entry.key != 'status') entry.key: entry.value,
              };
            }).toList(),
          },
        );
        final data = response.data ?? const <String, dynamic>{};
        serverChanged =
            serverChanged || ((data['applied_count'] as num? ?? 0) > 0);
        final results = (data['results'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        final resultsById = <String, Map<String, dynamic>>{
          for (final result in results)
            if (result['operation_id'] != null)
              result['operation_id'].toString(): result,
        };

        final progressed = await _withQueueLock(() async {
          final latest = await _readQueue(merchant);
          var progress = false;
          for (final item in batch) {
            final operationId = item['operation_id']?.toString();
            if (operationId == null) continue;
            final index = latest.indexWhere(
              (row) => row['operation_id']?.toString() == operationId,
            );
            if (index == -1) continue;
            final result = resultsById[operationId];
            if (result == null) {
              latest[index]['status'] = 'conflict';
              latest[index]['message'] =
                  'Aucune réponse du serveur pour cette opération.';
              progress = true;
              continue;
            }
            final status = result['status']?.toString();
            if (status == 'applied' || status == 'duplicate') {
              confirmed.add(latest.removeAt(index));
              progress = true;
            } else if (status == 'conflict' || status == 'rejected') {
              latest[index]['status'] = status;
              latest[index]['message'] =
                  result['message'] ?? 'Synchronisation à résoudre.';
              progress = true;
            } else {
              latest[index]['status'] = 'conflict';
              latest[index]['message'] =
                  'Réponse de synchronisation inattendue.';
              progress = true;
            }
          }
          await _writeQueue(merchant, latest);
          return progress;
        });

        if (!progressed) {
          lastError.value =
              'Synchronisation bloquée : aucune opération n’a pu être traitée.';
          break;
        }
      }

      if (Get.isRegistered<RemoteDataController>()) {
        // Reçoit aussi les changements faits sur les autres appareils.
        await Get.find<RemoteDataController>().refresh(force: serverChanged);
      }
      if (Get.isRegistered<ProductsController>()) {
        await Get.find<ProductsController>().uploadKeptImages({
          for (final item in confirmed)
            if (item['operation_type'] == 'product.update')
              (item['payload'] as Map)['product_id'].toString(),
        });
      }
      await _saveLastSync(merchant);
      offline.value = false;
    } on DioException catch (error) {
      final details = error.response?.data;
      offline.value =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout;
      lastError.value = offline.value
          ? ''
          : details is Map && details['detail'] != null
          ? details['detail'].toString()
          : _noAnswer;
    } catch (_) {
      lastError.value = 'La synchronisation a échoué. Rien n’est perdu.';
    } finally {
      if (confirmed.isNotEmpty) confirmedOperations.assignAll(confirmed);
      syncing.value = false;
      _running = false;
      if (_syncRequested) {
        final manual = _manualRequested;
        _syncRequested = _manualRequested = false;
        unawaited(syncNow(manual: manual));
      }
    }
  }

  Future<void> retryBlocked() async {
    final merchant = await _api.merchantId;
    if (merchant == null || merchant.isEmpty) return;
    await _withQueueLock(() async {
      final queue = await _readQueue(merchant);
      var changed = false;
      for (final item in queue) {
        if (item['status'] == 'conflict' || item['status'] == 'rejected') {
          item['status'] = 'pending';
          item.remove('message');
          changed = true;
        }
      }
      if (changed) await _writeQueue(merchant, queue);
    });
    await syncNow(manual: true);
  }
}
