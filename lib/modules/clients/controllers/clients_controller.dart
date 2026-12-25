import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../sales/models/sale.dart';
import '../models/client.dart';

class ClientsController extends GetxController {
  final clients = <Client>[].obs;
  final transactions = <ClientTransaction>[].obs;
  final searchQuery = ''.obs;
  final debtSearchQuery = ''.obs;
  final selectedClientId = ''.obs;
  final debtStatusFilter = Rxn<DebtStatus>();
  final debtsDueThisMonth = false.obs;
  final Map<String, Future<String?>> _pendingClientCreates = {};
  final Map<String, String> _serverClientIds = {};

  int get totalOutstanding =>
      clients.fold(0, (total, client) => total + client.outstandingBalance);

  int get clientsWithDebt =>
      clients.where((client) => client.outstandingBalance > 0).length;

  Debt debtOf(Client client) => Debt.fromLedger(
    client,
    transactions.where((item) => item.clientId == client.id),
  );

  /// Dettes en cours, de la plus ancienne échéance à la plus lointaine.
  List<Debt> get openDebts {
    final ledgers = <String, List<ClientTransaction>>{};
    for (final item in transactions) {
      ledgers.putIfAbsent(item.clientId, () => []).add(item);
    }
    final far = DateTime(9999);
    return [
      for (final client in clients)
        if (client.outstandingBalance > 0)
          Debt.fromLedger(client, ledgers[client.id] ?? const []),
    ]..sort((a, b) {
      final byDate = (a.dueDate ?? far).compareTo(b.dueDate ?? far);
      return byDate != 0 ? byDate : b.balance.compareTo(a.balance);
    });
  }

  /// Applique la recherche et les filtres du carnet de dettes.
  List<Debt> filterDebts(List<Debt> debts) {
    final query = debtSearchQuery.value.trim().toLowerCase();
    final status = debtStatusFilter.value;
    final thisMonth = debtsDueThisMonth.value;
    return debts.where((debt) {
      final dueDate = debt.dueDate;
      return (debt.client.name.toLowerCase().contains(query) ||
              debt.client.phone.toLowerCase().contains(query)) &&
          (status == null || debt.status == status) &&
          (!thisMonth || (dueDate != null && _isThisMonth(dueDate)));
    }).toList();
  }

  List<ClientTransaction> get repaymentsThisMonth => transactions
      .where(
        (item) =>
            item.type == ClientTransactionType.repayment &&
            _isThisMonth(item.date),
      )
      .toList();

  static bool _isThisMonth(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month;
  }

  List<Client> get filteredClients {
    final query = searchQuery.value.trim().toLowerCase();
    return clients.where((client) {
      return query.isEmpty ||
          client.name.toLowerCase().contains(query) ||
          client.phone.toLowerCase().contains(query);
    }).toList();
  }

  Client? get selectedClient => clientById(selectedClientId.value);

  Client? clientById(String? id) =>
      clients.firstWhereOrNull((client) => client.id == id);

  List<ClientTransaction> transactionsFor(String clientId) =>
      transactions
          .where((transaction) => transaction.clientId == clientId)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Compare les numéros sans espaces ni indicatif +226.
  bool phoneInUse(String phone, {String? exceptId}) {
    String normalize(String value) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      return digits.length == 11 && digits.startsWith('226')
          ? digits.substring(3)
          : digits;
    }

    final wanted = normalize(phone);
    return clients.any(
      (client) => client.id != exceptId && normalize(client.phone) == wanted,
    );
  }

  /// Dernier achat payé ou à crédit d’un client, ou de toute la boutique.
  ClientTransaction? lastPurchase([String? clientId]) {
    ClientTransaction? last;
    for (final item in transactions) {
      if (item.type == ClientTransactionType.repayment) continue;
      if (clientId != null && item.clientId != clientId) continue;
      if (last == null || item.date.isAfter(last.date)) last = item;
    }
    return last;
  }

  bool addClient({
    required String name,
    required String phone,
    String address = '',
    String notes = '',
  }) {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    if (cleanName.isEmpty || cleanPhone.isEmpty) return false;
    if (phoneInUse(cleanPhone)) return false;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    clients.insert(
      0,
      Client(
        id: id,
        name: cleanName,
        phone: cleanPhone,
        address: address.trim(),
        notes: notes.trim(),
        totalPurchases: 0,
        outstandingBalance: 0,
      ),
    );
    selectedClientId.value = id;
    _pendingClientCreates[id] = _createRemoteClient(
      id,
      cleanName,
      cleanPhone,
      address.trim(),
      notes.trim(),
    );
    return true;
  }

  Future<String?> ensureRemoteClient(String id) async {
    if (_serverClientIds.containsKey(id)) return _serverClientIds[id];
    if (RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) return id;
    return _pendingClientCreates[id];
  }

  bool updateClient({
    required String id,
    required String name,
    required String phone,
    required String address,
    required String notes,
  }) {
    final index = clients.indexWhere((client) => client.id == id);
    if (index == -1 || name.trim().isEmpty || phone.trim().isEmpty) {
      return false;
    }
    if (phoneInUse(phone, exceptId: id)) return false;
    clients[index] = clients[index].copyWith(
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      notes: notes.trim(),
    );
    unawaited(_updateRemoteClient(clients[index]));
    return true;
  }

  bool deleteClient(String id) {
    final client = clientById(id);
    if (client == null ||
        client.outstandingBalance > 0 ||
        client.totalPurchases > 0) {
      return false;
    }
    clients.removeWhere((item) => item.id == id);
    unawaited(_deleteRemoteClient(id));
    if (selectedClientId.value == id) {
      selectedClientId.value = clients.firstOrNull?.id ?? '';
    }
    return true;
  }

  bool registerCreditSale(String clientId, Sale sale) {
    final index = clients.indexWhere((client) => client.id == clientId);
    if (index == -1) return false;
    final client = clients[index];
    clients[index] = client.copyWith(
      totalPurchases: client.totalPurchases + sale.total,
      outstandingBalance: client.outstandingBalance + sale.total,
      lastActivity: sale.date,
    );
    transactions.insert(
      0,
      ClientTransaction(
        id: '${sale.receiptNumber}-credit',
        clientId: clientId,
        type: ClientTransactionType.creditSale,
        amount: sale.total,
        date: sale.date,
        description: 'Vente à crédit · ${sale.itemCount} article(s)',
        saleReference: sale.receiptNumber,
        dueDate: sale.dueDate,
        note: sale.note,
      ),
    );
    return true;
  }

  bool registerPaidSale(String clientId, Sale sale) {
    final index = clients.indexWhere((client) => client.id == clientId);
    if (index == -1 || sale.paymentMethod == PaymentMethod.credit) return false;
    final client = clients[index];
    clients[index] = client.copyWith(
      totalPurchases: client.totalPurchases + sale.total,
      lastActivity: sale.date,
    );
    transactions.insert(
      0,
      ClientTransaction(
        id: '${sale.receiptNumber}-paid',
        clientId: clientId,
        type: ClientTransactionType.paidSale,
        amount: sale.total,
        date: sale.date,
        description: 'Achat payé · ${sale.paymentMethod.label}',
        saleReference: sale.receiptNumber,
      ),
    );
    return true;
  }

  /// Enregistre un remboursement et renvoie son écriture, ou `null` si le
  /// montant est invalide.
  ClientTransaction? recordRepayment({
    required String clientId,
    required int amount,
    required String method,
    required String note,
    DateTime? day,
  }) {
    final client = clientById(clientId);
    if (client == null || amount <= 0 || amount > client.outstandingBalance) {
      return null;
    }
    final now = DateTime.now();
    final backdated = day != null && !DateUtils.isSameDay(day, now);
    var date = backdated
        ? DateTime(day.year, day.month, day.day, now.hour, now.minute)
        : now;
    // Jamais avant le crédit remboursé, sinon le carnet serait incohérent.
    final since = debtOf(client).since;
    if (since != null && date.isBefore(since)) date = since;
    final operationId = Get.find<OfflineSyncService>().createOperationId();
    final entry = applyRepayment(
      operationId: operationId,
      client: client,
      amount: amount,
      method: method,
      note: note.trim(),
      date: date,
    );
    unawaited(_repayRemote(entry, backdated: backdated));
    return entry;
  }

  /// Répercute un remboursement sur le solde et le carnet du client.
  ClientTransaction applyRepayment({
    required String operationId,
    required Client client,
    required int amount,
    required String method,
    required String note,
    required DateTime date,
  }) {
    final index = clients.indexWhere((item) => item.id == client.id);
    clients[index] = client.copyWith(
      outstandingBalance: max(0, client.outstandingBalance - amount),
      lastActivity: date,
    );
    final entry = ClientTransaction(
      id: operationId,
      clientId: client.id,
      type: ClientTransactionType.repayment,
      amount: amount,
      date: date,
      description: '${note.isEmpty ? 'Remboursement' : note} · $method',
      method: method,
      note: note,
    );
    transactions.insert(0, entry);
    return entry;
  }

  Future<String?> _createRemoteClient(
    String localId,
    String name,
    String phone,
    String address,
    String notes,
  ) async {
    try {
      final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
        '${ApiClient.instance.merchantPath}/clients',
        data: {
          'full_name': name,
          'phone': phone,
          'address': address,
          'notes': notes,
        },
      );
      final index = clients.indexWhere((client) => client.id == localId);
      final serverId = response.data!['id'].toString();
      _serverClientIds[localId] = serverId;
      if (selectedClientId.value == localId) selectedClientId.value = serverId;
      if (index >= 0) clients[index] = clients[index].copyWith(id: serverId);
      await Get.find<RemoteDataController>().loadFromServer();
      return serverId;
    } on DioException catch (e) {
      if (e.response == null) {
        final id = await Get.find<OfflineSyncService>().enqueue(
          'client.create',
          {
            'full_name': name,
            'phone': phone,
            'address': address.isEmpty ? null : address,
            'notes': notes.isEmpty ? null : notes,
          },
        );
        final index = clients.indexWhere((client) => client.id == localId);
        _serverClientIds[localId] = id;
        _pendingClientCreates.remove(localId);
        if (index >= 0) clients[index] = clients[index].copyWith(id: id);
        if (selectedClientId.value == localId) selectedClientId.value = id;
        return id;
      }
      _showApiError('Client non enregistré', e);
      await Get.find<RemoteDataController>().loadFromServer();
      return null;
    }
  }

  Future<void> _updateRemoteClient(Client client) async {
    // La création peut être encore en cours : attendre l’identifiant définitif.
    final id = await ensureRemoteClient(client.id);
    if (id == null) return;
    final payload = {
      'full_name': client.name,
      'phone': client.phone,
      'address': client.address,
      'notes': client.notes,
    };
    try {
      await ApiClient.instance.dio.patch<void>(
        '${ApiClient.instance.merchantPath}/clients/$id',
        data: payload,
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('client.update', {
          'client_id': id,
          ...payload,
        }, clientUpdatedAt: DateTime.now());
        return;
      }
      _showApiError('Client non modifié', e);
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  Future<void> _deleteRemoteClient(String localId) async {
    // La création peut être encore en cours : attendre l’identifiant définitif.
    final id = await ensureRemoteClient(localId);
    if (id == null) return;
    try {
      await ApiClient.instance.dio.delete<void>(
        '${ApiClient.instance.merchantPath}/clients/$id',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('client.delete', {
          'client_id': id,
        });
        return;
      }
      _showApiError('Client non supprimé', e);
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  Future<void> _repayRemote(
    ClientTransaction entry, {
    required bool backdated,
  }) async {
    final payload = {
      'amount': entry.amount,
      'payment_method': switch (entry.method) {
        'Orange Money' => 'orange_money',
        'Moov Money' => 'moov_money',
        _ => 'cash',
      },
      'note': entry.note.isEmpty ? null : entry.note,
    };
    final sync = Get.find<OfflineSyncService>();
    // Même clé que l’appel direct : si le serveur a déjà traité la requête
    // mais que la réponse s’est perdue, la synchronisation ne doublera pas
    // le remboursement.
    Future<void> enqueue() => sync.enqueue(
      'credit.repayment',
      {'client_id': entry.clientId, ...payload},
      operationId: entry.id,
      occurredAt: entry.date,
    );
    // L’appel direct date toujours le remboursement du jour.
    if (backdated) return enqueue();
    try {
      final deviceId = await sync.deviceId();
      await ApiClient.instance.dio.post<void>(
        '${ApiClient.instance.merchantPath}/clients/${entry.clientId}/repayments',
        data: payload,
        options: Options(
          headers: {
            'Idempotency-Key': sync.idempotencyKeyFor(entry.id),
            'X-Device-ID': deviceId,
          },
        ),
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) return enqueue();
      _showApiError('Remboursement non enregistré', e);
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  static void _showApiError(String title, DioException e) {
    final data = e.response?.data;
    Get.snackbar(
      title,
      data is Map ? '${data['detail']}' : e.message ?? 'Erreur serveur.',
    );
  }
}
