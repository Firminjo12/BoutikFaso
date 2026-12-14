import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'api_client.dart';
import 'remote_data_controller.dart';

/// Durable outbox for mutations created while the API is unreachable.
class OfflineSyncService extends GetxService with WidgetsBindingObserver {
  final pendingCount = 0.obs;
  final pendingOperations = <Map<String, dynamic>>[].obs;
  final conflicts = 0.obs;
  final syncing = false.obs;
  final lastSyncAt = Rxn<DateTime>();
  final lastError = ''.obs;
  final ApiClient _api = ApiClient.instance;
  Timer? _retryTimer;
  String? _deviceId;
  bool _running = false;
  bool _syncRequested = false;
  Future<void> _queueLock = Future<void>.value();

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

  Future<String> _cursorKey(String merchant) async =>
      'boutik_faso.sync.cursor.${await _scopeKey(merchant)}';

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(syncNow());
    });
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(syncNow());
  }

  void _publishQueue(List<Map<String, dynamic>> queue) {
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
    _deviceId ??= await _api.storage.read(
      key: 'boutik_faso.sync.device_id',
    );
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

  Future<void> syncNow() async {
    if (_running) {
      _syncRequested = true;
      return;
    }
    _running = true;
    syncing.value = true;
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
          return queue
              .where((item) => item['status'] == 'pending')
              .take(500)
              .toList();
        });
        if (batch.isEmpty) break;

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
              latest.removeAt(index);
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

      var cursor = await _api.storage.read(key: await _cursorKey(merchant));
      while (true) {
        final pulled = await _api.dio.get<Map<String, dynamic>>(
          '/sync/pull',
          queryParameters: {
            'cursor': ?cursor,
            'limit': 500,
          },
        );
        final pullData = pulled.data ?? const <String, dynamic>{};
        serverChanged =
            serverChanged ||
            [
              'categories',
              'products',
              'clients',
              'sales',
              'credit_entries',
              'expenses',
              'stock_movements',
            ].any(
              (key) => (pullData[key] as List<dynamic>? ?? const []).isNotEmpty,
            );
        final nextCursor = pullData['next_cursor']?.toString();
        if (nextCursor == null ||
            nextCursor.isEmpty ||
            nextCursor == cursor) {
          break;
        }
        cursor = nextCursor;
        await _api.storage.write(
          key: await _cursorKey(merchant),
          value: nextCursor,
        );
        if (pullData['has_more'] != true) break;
      }
      lastSyncAt.value = DateTime.now();
      if (serverChanged && Get.isRegistered<RemoteDataController>()) {
        unawaited(Get.find<RemoteDataController>().loadFromServer());
      }
    } on DioException catch (error) {
      final details = error.response?.data;
      lastError.value = details is Map && details['detail'] != null
          ? details['detail'].toString()
          : 'En attente du réseau.';
    } catch (error) {
      lastError.value = error.toString();
    } finally {
      syncing.value = false;
      _running = false;
      if (_syncRequested) {
        _syncRequested = false;
        unawaited(syncNow());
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
    await syncNow();
  }
}
