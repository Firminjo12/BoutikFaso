import 'dart:async';

import 'package:dio/dio.dart';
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
  final Map<String, Future<String?>> _pendingClientCreates = {};
  final Map<String, String> _serverClientIds = {};

  int get totalOutstanding =>
      clients.fold(0, (total, client) => total + client.outstandingBalance);

  int get clientsWithDebt =>
      clients.where((client) => client.outstandingBalance > 0).length;

  int get totalRepaid => transactions
      .where(
        (transaction) => transaction.type == ClientTransactionType.repayment,
      )
      .fold(0, (total, transaction) => total + transaction.amount);

  List<Client> get filteredDebtors {
    final query = debtSearchQuery.value.trim().toLowerCase();
    return clients.where((client) {
        if (client.outstandingBalance <= 0) return false;
        return query.isEmpty ||
            client.name.toLowerCase().contains(query) ||
            client.phone.toLowerCase().contains(query);
      }).toList()
      ..sort((a, b) => b.outstandingBalance.compareTo(a.outstandingBalance));
  }

  int get repaymentsToday {
    final now = DateTime.now();
    return transactions
        .where(
          (transaction) =>
              transaction.type == ClientTransactionType.repayment &&
              transaction.date.year == now.year &&
              transaction.date.month == now.month &&
              transaction.date.day == now.day,
        )
        .fold(0, (total, transaction) => total + transaction.amount);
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

  bool addClient({
    required String name,
    required String phone,
    String address = '',
  }) {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    if (cleanName.isEmpty || cleanPhone.isEmpty) return false;
    if (clients.any((client) => client.phone == cleanPhone)) return false;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    clients.insert(
      0,
      Client(
        id: id,
        name: cleanName,
        phone: cleanPhone,
        address: address.trim(),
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
  }) {
    final index = clients.indexWhere((client) => client.id == id);
    if (index == -1 || name.trim().isEmpty || phone.trim().isEmpty) {
      return false;
    }
    if (clients.any(
      (client) => client.id != id && client.phone == phone.trim(),
    )) {
      return false;
    }
    clients[index] = clients[index].copyWith(
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
    );
    unawaited(
      _updateRemoteClient(id, name.trim(), phone.trim(), address.trim()),
    );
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

  bool recordRepayment({
    required String clientId,
    required int amount,
    required String method,
    required String note,
  }) {
    final index = clients.indexWhere((client) => client.id == clientId);
    if (index == -1 || amount <= 0) return false;
    final client = clients[index];
    if (amount > client.outstandingBalance) return false;
    final now = DateTime.now();
    final operationId = Get.find<OfflineSyncService>().createOperationId();
    clients[index] = client.copyWith(
      outstandingBalance: client.outstandingBalance - amount,
      lastActivity: now,
    );
    transactions.insert(
      0,
      ClientTransaction(
        id: operationId,
        clientId: clientId,
        type: ClientTransactionType.repayment,
        amount: amount,
        date: now,
        description: note.trim().isEmpty
            ? 'Remboursement · $method'
            : '${note.trim()} · $method',
      ),
    );
    unawaited(_repayRemote(clientId, amount, method, note, operationId));
    return true;
  }

  Future<String?> _createRemoteClient(
    String localId,
    String name,
    String phone,
    String address,
  ) async {
    try {
      final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
        '${ApiClient.instance.merchantPath}/clients',
        data: {'full_name': name, 'phone': phone, 'address': address},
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

  Future<void> _updateRemoteClient(
    String id,
    String name,
    String phone,
    String address,
  ) async {
    try {
      await ApiClient.instance.dio.patch<void>(
        '${ApiClient.instance.merchantPath}/clients/$id',
        data: {'full_name': name, 'phone': phone, 'address': address},
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('client.update', {
          'client_id': id,
          'full_name': name,
          'phone': phone,
          'address': address,
        }, clientUpdatedAt: DateTime.now());
        return;
      }
      _showApiError('Client non modifié', e);
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  Future<void> _deleteRemoteClient(String id) async {
    try {
      await ApiClient.instance.dio.delete<void>(
        '${ApiClient.instance.merchantPath}/clients/$id',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      _showApiError('Client non supprimé', e);
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  Future<void> _repayRemote(
    String clientId,
    int amount,
    String label,
    String note,
    String operationId,
  ) async {
    final method = switch (label) {
      'Orange Money' => 'orange_money',
      'Moov Money' => 'moov_money',
      _ => 'cash',
    };
    final sync = Get.find<OfflineSyncService>();
    try {
      final deviceId = await sync.deviceId();
      await ApiClient.instance.dio.post<void>(
        '${ApiClient.instance.merchantPath}/clients/$clientId/repayments',
        data: {
          'amount': amount,
          'payment_method': method,
          'note': note.trim().isEmpty ? null : note.trim(),
        },
        options: Options(
          headers: {
            'Idempotency-Key': sync.idempotencyKeyFor(operationId),
            'X-Device-ID': deviceId,
          },
        ),
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        // Même clé que l’appel direct : si le serveur a déjà traité la requête
        // mais que la réponse s’est perdue, la synchronisation ne doublera pas
        // le remboursement.
        await sync.enqueue('credit.repayment', {
          'client_id': clientId,
          'amount': amount,
          'payment_method': method,
          'note': note.trim().isEmpty ? null : note.trim(),
        }, operationId: operationId);
        return;
      }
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
