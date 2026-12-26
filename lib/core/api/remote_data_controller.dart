import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../modules/cashier/controllers/cart_controller.dart';
import '../../modules/clients/controllers/clients_controller.dart';
import '../../modules/clients/models/client.dart';
import '../../modules/expenses/controllers/expenses_controller.dart';
import '../../modules/expenses/models/expense.dart';
import '../../modules/products/controllers/products_controller.dart';
import '../../modules/products/models/product.dart';
import '../../modules/sales/controllers/sales_controller.dart';
import '../../modules/sales/models/sale.dart';
import '../../modules/stock/controllers/stock_controller.dart';
import '../../modules/stock/models/stock_movement.dart';
import 'api_client.dart';
import 'offline_sync_service.dart';

class RemoteDataController extends GetxService {
  final api = ApiClient.instance;
  final loading = false.obs;
  final error = ''.obs;
  final categoryIds = <String, String>{};
  final merchants = <Map<String, dynamic>>[].obs;
  final activeMerchantName = ''.obs;
  final activeMerchantAddress = ''.obs;
  final activeMerchantId = ''.obs;
  final activeUserName = ''.obs;
  final activeUserPhone = ''.obs;
  final activeRole = ''.obs;
  final todayDashboard = <String, dynamic>{}.obs;
  final weekDashboard = <String, dynamic>{}.obs;
  final monthSummary = <String, dynamic>{}.obs;
  int _loadGeneration = 0;

  String get merchantPath => api.merchantPath;

  Future<String> _cacheKey(String merchantId) async {
    final accountId = await api.accountId;
    if (accountId == null || accountId.isEmpty) {
      throw StateError('Le compte local n’est pas encore identifié.');
    }
    return 'boutik_faso.cache.$accountId.$merchantId';
  }

  /// Oublie les données affichées à la déconnexion : le compte suivant ne doit
  /// pas les voir. Elles seront relues depuis l’appareil ou le serveur.
  void clearMemory() {
    _loadGeneration++;
    activeMerchantId.value = '';
    activeMerchantName.value = '';
    activeMerchantAddress.value = '';
    activeUserName.value = '';
    activeUserPhone.value = '';
    activeRole.value = '';
    merchants.clear();
    todayDashboard.clear();
    weekDashboard.clear();
    monthSummary.clear();
    if (Get.isRegistered<CartController>()) Get.find<CartController>().clear();
    if (Get.isRegistered<ProductsController>()) {
      Get.find<ProductsController>().products.clear();
    }
    if (Get.isRegistered<ClientsController>()) {
      Get.find<ClientsController>()
        ..clients.clear()
        ..transactions.clear()
        ..selectedClientId.value = '';
    }
    if (Get.isRegistered<SalesController>()) {
      Get.find<SalesController>().sales.clear();
    }
    if (Get.isRegistered<ExpensesController>()) {
      Get.find<ExpensesController>().expenses.clear();
    }
    if (Get.isRegistered<StockController>()) {
      Get.find<StockController>().movements.clear();
    }
    if (Get.isRegistered<OfflineSyncService>()) {
      Get.find<OfflineSyncService>().appliedInMemory.clear();
    }
  }

  Future<void> loadFromServer() async {
    if (ApiClient.localOnlyMode) {
      final merchantId = await api.merchantId ?? '';
      activeMerchantId.value = merchantId;
      final profile = await api.localProfile();
      final shop = profile['merchant_name'] ?? '';
      activeMerchantName.value = shop.isEmpty ? 'Ma boutique' : shop;
      activeMerchantAddress.value = profile['merchant_address'] ?? '';
      activeUserName.value = profile['user_name'] ?? '';
      activeUserPhone.value = profile['user_phone'] ?? '';
      activeRole.value = 'owner';
      if (merchantId.isNotEmpty) {
        final restored = await _restoreSnapshot();
        if (!restored) await _reapplyQueuedChanges(merchantId);
      }
      return;
    }
    final generation = ++_loadGeneration;
    loading.value = true;
    error.value = '';
    try {
      final merchantId = await api.merchantId;
      if (merchantId == null || merchantId.isEmpty) {
        // Compte sans boutique : seul le nom est utile à l’accueil.
        final me = (await api.dio.get<Map<String, dynamic>>('/me')).data;
        if (generation != _loadGeneration) return;
        activeUserName.value = (me?['user']?['full_name'] ?? '').toString();
        activeUserPhone.value = (me?['user']?['phone'] ?? '').toString();
        return;
      }
      api.selectMerchant(merchantId);
      activeMerchantId.value = merchantId;
      final merchantResponse = await api.dio.get<Map<String, dynamic>>('/me');
      if (generation != _loadGeneration) return;
      final me = merchantResponse.data!;
      final userId = me['user']?['id']?.toString();
      if (userId != null && userId.isNotEmpty) await api.setAccountId(userId);
      final merchantList = (await api.dio.get<List<dynamic>>('/me/merchants'))
          .data!
          .cast<Map<String, dynamic>>();
      if (generation != _loadGeneration) return;
      activeMerchantName.value = (me['active_merchant']?['name'] ?? '')
          .toString();
      activeMerchantAddress.value = (me['active_merchant']?['address'] ?? '')
          .toString();
      activeUserName.value = (me['user']?['full_name'] ?? '').toString();
      activeUserPhone.value = (me['user']?['phone'] ?? '').toString();
      activeRole.value = (me['role'] ?? '').toString();
      merchants.assignAll(merchantList);
      final collections = await Future.wait<List<dynamic>>([
        _fetchAll('$merchantPath/products'),
        _fetchAll('$merchantPath/clients'),
        _fetchAll('$merchantPath/expenses'),
        _fetchAll('$merchantPath/sales'),
        _fetchAll('$merchantPath/stock/movements'),
      ]);
      final categoriesResponse = await api.dio.get<List<dynamic>>(
        '$merchantPath/categories',
      );
      final dashboards = await Future.wait<Map<String, dynamic>>([
        api.dio
            .get<Map<String, dynamic>>(
              '$merchantPath/dashboard',
              queryParameters: {'period': 'today'},
            )
            .then((response) => response.data!),
        api.dio
            .get<Map<String, dynamic>>(
              '$merchantPath/dashboard',
              queryParameters: {'period': 'week'},
            )
            .then((response) => response.data!),
        api.dio
            .get<Map<String, dynamic>>(
              '$merchantPath/reports/summary',
              queryParameters: {'period': 'month'},
            )
            .then((response) => response.data!),
      ]);
      if (generation != _loadGeneration) return;
      final categories = (categoriesResponse.data ?? const <dynamic>[])
          .cast<Map<String, dynamic>>();
      categoryIds
        ..clear()
        ..addEntries(
          categories.map(
            (row) => MapEntry(row['name'].toString(), row['id'].toString()),
          ),
        );
      final productRows = collections[0].cast<Map<String, dynamic>>();
      final clientRows = collections[1].cast<Map<String, dynamic>>();
      final expenseRows = collections[2].cast<Map<String, dynamic>>();
      final saleRows = collections[3].cast<Map<String, dynamic>>();
      final movementRows = collections[4].cast<Map<String, dynamic>>();
      final clientTransactions = await _clientTransactions(clientRows);
      if (generation != _loadGeneration) return;
      await api.storage.write(
        key: await _cacheKey(merchantId),
        value: jsonEncode({
          'merchant_name': activeMerchantName.value,
          'merchant_address': activeMerchantAddress.value,
          'user_name': activeUserName.value,
          'user_phone': activeUserPhone.value,
          'role': activeRole.value,
          'merchants': merchantList,
          'categories': categories,
          'products': productRows,
          'clients': clientRows,
          'sales': saleRows,
          'expenses': expenseRows,
          'movements': movementRows,
          'today': dashboards[0],
          'week': dashboards[1],
          'month': dashboards[2],
          'transactions': clientTransactions
              .map(
                (item) => {
                  'id': item.id,
                  'client_id': item.clientId,
                  'type': item.type.name,
                  'amount': item.amount,
                  'date': item.date.toIso8601String(),
                  'description': item.description,
                  'sale_reference': item.saleReference,
                  'due_date': item.dueDate?.toIso8601String(),
                  'note': item.note,
                  'method': item.method,
                },
              )
              .toList(),
        }),
      );
      todayDashboard.assignAll(dashboards[0]);
      weekDashboard.assignAll(dashboards[1]);
      monthSummary.assignAll(dashboards[2]);

      if (Get.isRegistered<ProductsController>()) {
        final products = Get.find<ProductsController>();
        products.categories.assignAll(
          categories.map((row) => row['name'].toString()),
        );
        products.products.assignAll(productRows.map(_product));
      }
      if (Get.isRegistered<ClientsController>()) {
        final clients = Get.find<ClientsController>();
        final purchases = <String, int>{};
        for (final sale in saleRows) {
          final clientId = sale['client_id']?.toString();
          if (clientId != null) {
            purchases.update(
              clientId,
              (value) => value + _int(sale['total_amount']),
              ifAbsent: () => _int(sale['total_amount']),
            );
          }
        }
        clients.clients.assignAll(
          clientRows.map(
            (row) => _client(row, purchases[row['id'].toString()] ?? 0),
          ),
        );
        clients.transactions.assignAll(clientTransactions);
        clients.selectedClientId.value = clients.clients.firstOrNull?.id ?? '';
      }
      if (Get.isRegistered<SalesController>()) {
        Get.find<SalesController>().sales.assignAll(saleRows.map(saleFromApi));
      }
      if (Get.isRegistered<ExpensesController>()) {
        Get.find<ExpensesController>().expenses.assignAll(
          expenseRows.map(_expense),
        );
      }
      if (Get.isRegistered<StockController>()) {
        Get.find<StockController>().movements.assignAll(
          movementRows.map(_movement),
        );
      }
    } on DioException catch (e) {
      error.value = _message(e);
      final restored = await _restoreSnapshot();
      if (!restored) Get.snackbar('Erreur de synchronisation', error.value);
    } catch (e) {
      error.value = e.toString();
      final restored = await _restoreSnapshot();
      if (!restored) Get.snackbar('Erreur de synchronisation', error.value);
    } finally {
      if (generation == _loadGeneration) loading.value = false;
    }
  }

  Future<bool> _restoreSnapshot() async {
    final merchantId = await api.merchantId;
    if (merchantId == null) return false;
    final raw = await api.storage.read(key: await _cacheKey(merchantId));
    if (raw == null) return false;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      List<Map<String, dynamic>> rows(String key) =>
          (data[key] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
      final categories = rows('categories');
      final productRows = rows('products');
      final clientRows = rows('clients');
      final saleRows = rows('sales');
      categoryIds
        ..clear()
        ..addEntries(
          categories.map(
            (row) => MapEntry(row['name'].toString(), row['id'].toString()),
          ),
        );
      merchants.assignAll(rows('merchants'));
      activeMerchantId.value = merchantId;
      activeMerchantName.value = data['merchant_name']?.toString() ?? '';
      activeMerchantAddress.value = data['merchant_address']?.toString() ?? '';
      activeUserName.value = data['user_name']?.toString() ?? '';
      activeUserPhone.value = data['user_phone']?.toString() ?? '';
      activeRole.value = data['role']?.toString() ?? '';
      todayDashboard.assignAll(
        (data['today'] as Map?)?.cast<String, dynamic>() ?? {},
      );
      weekDashboard.assignAll(
        (data['week'] as Map?)?.cast<String, dynamic>() ?? {},
      );
      monthSummary.assignAll(
        (data['month'] as Map?)?.cast<String, dynamic>() ?? {},
      );
      if (Get.isRegistered<ProductsController>()) {
        final controller = Get.find<ProductsController>();
        controller.categories.assignAll(
          categories.map((row) => row['name'].toString()),
        );
        controller.products.assignAll(productRows.map(_product));
      }
      if (Get.isRegistered<ClientsController>()) {
        final controller = Get.find<ClientsController>();
        final purchases = <String, int>{};
        for (final sale in saleRows) {
          final id = sale['client_id']?.toString();
          if (id != null) {
            purchases.update(
              id,
              (value) => value + _int(sale['total_amount']),
              ifAbsent: () => _int(sale['total_amount']),
            );
          }
        }
        controller.clients.assignAll(
          clientRows.map(
            (row) => _client(row, purchases[row['id'].toString()] ?? 0),
          ),
        );
        controller.transactions.assignAll(
          rows('transactions').map(
            (row) => ClientTransaction(
              id: row['id'].toString(),
              clientId: row['client_id'].toString(),
              type: ClientTransactionType.values.firstWhere(
                (value) => value.name == row['type'],
                orElse: () => ClientTransactionType.creditSale,
              ),
              amount: _int(row['amount']),
              date: DateTime.parse(row['date'].toString()),
              description: row['description'].toString(),
              saleReference: row['sale_reference']?.toString(),
              dueDate: DateTime.tryParse(row['due_date']?.toString() ?? ''),
              note: (row['note'] ?? '').toString(),
              method: row['method']?.toString(),
            ),
          ),
        );
        controller.selectedClientId.value =
            controller.clients.firstOrNull?.id ?? '';
      }
      if (Get.isRegistered<SalesController>()) {
        Get.find<SalesController>().sales.assignAll(saleRows.map(saleFromApi));
      }
      if (Get.isRegistered<ExpensesController>()) {
        Get.find<ExpensesController>().expenses.assignAll(
          rows('expenses').map(_expense),
        );
      }
      if (Get.isRegistered<StockController>()) {
        Get.find<StockController>().movements.assignAll(
          rows('movements').map(_movement),
        );
      }
      // Les contrôleurs viennent d’être réinitialisés : tout est à rejouer.
      if (Get.isRegistered<OfflineSyncService>()) {
        Get.find<OfflineSyncService>().appliedInMemory.clear();
      }
      await _reapplyQueuedChanges(merchantId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _reapplyQueuedChanges(String merchantId) async {
    final raw = await api.storage.read(key: await _queueCacheKey(merchantId));
    if (raw == null) return;
    final queue = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    final products = Get.isRegistered<ProductsController>()
        ? Get.find<ProductsController>()
        : null;
    final clients = Get.isRegistered<ClientsController>()
        ? Get.find<ClientsController>()
        : null;
    final expenses = Get.isRegistered<ExpensesController>()
        ? Get.find<ExpensesController>()
        : null;
    final stock = Get.isRegistered<StockController>()
        ? Get.find<StockController>()
        : null;
    final sales = Get.isRegistered<SalesController>()
        ? Get.find<SalesController>()
        : null;
    final applied = Get.isRegistered<OfflineSyncService>()
        ? Get.find<OfflineSyncService>().appliedInMemory
        : <String>{};
    for (final operation in queue) {
      final id = operation['operation_id'].toString();
      if (!applied.add(id)) continue;
      final payload = (operation['payload'] as Map).cast<String, dynamic>();
      switch (operation['operation_type']) {
        case 'category.create':
          final name = payload['name'].toString();
          if (products != null && !products.categories.contains(name)) {
            products.categories.add(name);
          }
          categoryIds[name] = id;
        case 'category.update':
          final from = payload['old_name'].toString();
          final to = payload['name'].toString();
          final categoryId = categoryIds.remove(from) ?? payload['category_id'];
          if (categoryId != null) categoryIds[to] = categoryId.toString();
          if (products != null) {
            final index = products.categories.indexOf(from);
            if (index >= 0) products.categories[index] = to;
            for (var i = 0; i < products.products.length; i++) {
              if (products.products[i].category == from) {
                products.products[i] = products.products[i].copyWith(
                  category: to,
                );
              }
            }
          }
        case 'category.delete':
          final name = payload['name'].toString();
          products?.categories.remove(name);
          categoryIds.remove(name);
        case 'product.delete':
          products?.products.removeWhere(
            (item) => item.id == payload['product_id'],
          );
        case 'client.delete':
          clients?.clients.removeWhere(
            (item) => item.id == payload['client_id'],
          );
        case 'expense.delete':
          expenses?.expenses.removeWhere(
            (item) => item.id == payload['expense_id'],
          );
        case 'product.create':
          if (products == null ||
              products.products.any((item) => item.id == id)) {
            break;
          }
          final category =
              categoryIds.entries
                  .where((entry) => entry.value == payload['category_id'])
                  .firstOrNull
                  ?.key ??
              'Sans catégorie';
          products.products.insert(
            0,
            Product(
              id: id,
              name: payload['name'].toString(),
              category: category,
              purchasePrice: _int(payload['purchase_price']),
              salePrice: _int(payload['sale_price']),
              quantity: _int(payload['initial_quantity']),
              alertThreshold: _int(payload['stock_alert_threshold']),
              sku: payload['sku']?.toString() ?? '',
              description: payload['description']?.toString() ?? '',
            ),
          );
        case 'product.update':
          final index =
              products?.products.indexWhere(
                (item) => item.id == payload['product_id'],
              ) ??
              -1;
          if (products != null && index >= 0) {
            final product = products.products[index];
            products.products[index] = product.copyWith(
              name: payload['name']?.toString(),
              category: categoryIds.entries
                  .where((entry) => entry.value == payload['category_id'])
                  .firstOrNull
                  ?.key,
              sku: payload['sku']?.toString() ?? '',
              description: payload['description']?.toString(),
              purchasePrice: _int(payload['purchase_price']),
              salePrice: _int(payload['sale_price']),
              alertThreshold: _int(payload['stock_alert_threshold']),
            );
          }
        case 'client.create':
          if (clients == null || clients.clients.any((item) => item.id == id)) {
            break;
          }
          clients.clients.insert(
            0,
            Client(
              id: id,
              name: payload['full_name'].toString(),
              phone: payload['phone']?.toString() ?? '',
              address: payload['address']?.toString() ?? '',
              notes: payload['notes']?.toString() ?? '',
              totalPurchases: 0,
              outstandingBalance: 0,
            ),
          );
        case 'client.update':
          final index =
              clients?.clients.indexWhere(
                (item) => item.id == payload['client_id'],
              ) ??
              -1;
          if (clients != null && index >= 0) {
            clients.clients[index] = clients.clients[index].copyWith(
              name: payload['full_name']?.toString(),
              phone: payload['phone']?.toString(),
              address: payload['address']?.toString(),
              notes: payload['notes']?.toString(),
            );
          }
        case 'expense.create':
          if (expenses == null ||
              expenses.expenses.any((item) => item.id == id)) {
            break;
          }
          expenses.expenses.insert(
            0,
            Expense(
              id: id,
              description: payload['label'].toString(),
              category: payload['category'].toString(),
              amount: _int(payload['amount']),
              date: DateTime.parse(payload['spent_at'].toString()).toLocal(),
              note: payload['note']?.toString() ?? '',
            ),
          );
        case 'stock.movement':
          final productIndex =
              products?.products.indexWhere(
                (item) => item.id == payload['product_id'],
              ) ??
              -1;
          if (products == null ||
              stock == null ||
              productIndex < 0 ||
              stock.movements.any((item) => item.id == id)) {
            break;
          }
          final product = products.products[productIndex];
          final movementType = payload['movement_type'] == 'entry'
              ? StockMovementType.entry
              : payload['movement_type'] == 'loss'
              ? StockMovementType.loss
              : StockMovementType.exit;
          final quantity = _int(payload['quantity']);
          products.products[productIndex] = product.copyWith(
            quantity:
                product.quantity +
                (movementType == StockMovementType.entry
                    ? quantity
                    : -quantity),
          );
          stock.movements.insert(
            0,
            StockMovement(
              id: id,
              productId: product.id,
              productName: product.name,
              type: movementType,
              quantity: quantity,
              date: DateTime.parse(operation['occurred_at'].toString()),
              note: payload['note']?.toString() ?? '',
            ),
          );
        case 'sale.create':
          if (sales == null || products == null) break;
          final receiptNumber =
              payload['local_receipt_number']?.toString() ??
              'BF-LOCAL-${id.substring(0, 8).toUpperCase()}';
          if (sales.sales.any((item) => item.receiptNumber == receiptNumber)) {
            break;
          }
          final lines = <SaleLine>[];
          for (final line
              in (payload['lines'] as List).cast<Map<String, dynamic>>()) {
            final productIndex = products.products.indexWhere(
              (item) => item.id == line['product_id'],
            );
            if (productIndex < 0) continue;
            final product = products.products[productIndex];
            final quantity = _int(line['quantity']);
            lines.add(
              SaleLine(
                productId: product.id,
                productName: product.name,
                quantity: quantity,
                unitPrice: product.salePrice,
                purchasePrice: product.purchasePrice,
              ),
            );
          }
          final client = clients?.clientById(payload['client_id']?.toString());
          final method = switch (payload['payment_method']) {
            'orange_money' => PaymentMethod.orangeMoney,
            'moov_money' => PaymentMethod.moovMoney,
            'credit' => PaymentMethod.credit,
            _ => PaymentMethod.cash,
          };
          final discount = _int(payload['discount_amount'] ?? 0);
          final received = payload['local_amount_received'];
          sales.applyLocalSale(
            id,
            Sale(
              receiptNumber: receiptNumber,
              date: DateTime.parse(operation['occurred_at'].toString())
                  .toLocal(),
              paymentMethod: method,
              lines: lines,
              total: lines.fold(-discount, (sum, line) => sum + line.total),
              discount: discount,
              pending:
                  operation['status'] != OfflineSyncService.confirmedStatus,
              clientId: client?.id,
              clientName: client?.name,
              amountReceived: received == null ? null : _int(received),
              dueDate: DateTime.tryParse(
                payload['local_due_date']?.toString() ?? '',
              ),
              note: payload['local_note']?.toString() ?? '',
            ),
          );
        case 'credit.repayment':
          final client = clients?.clientById(payload['client_id']?.toString());
          if (client == null ||
              clients!.transactions.any((item) => item.id == id)) {
            break;
          }
          clients.applyRepayment(
            operationId: id,
            client: client,
            amount: _int(payload['amount']),
            method: _payment(payload['payment_method'].toString()).label,
            note: payload['note']?.toString() ?? '',
            date: DateTime.parse(operation['occurred_at'].toString()).toLocal(),
          );
      }
    }
    await products?.restoreLocalImages();
  }

  Future<String> _queueCacheKey(String merchantId) async {
    final accountId = await api.accountId;
    if (accountId == null || accountId.isEmpty) {
      throw StateError('Le compte local n’est pas encore identifié.');
    }
    return 'boutik_faso.sync.queue.$accountId.$merchantId';
  }

  Future<bool> switchMerchant(String id) async {
    try {
      final response = await api.dio.post<Map<String, dynamic>>(
        '/merchants/$id/switch',
      );
      await api.saveTokens(response.data!);
      api.selectMerchant(id);
      await loadFromServer();
      return true;
    } on DioException catch (e) {
      Get.snackbar('Changement impossible', _message(e));
      return false;
    }
  }

  Future<bool> addMerchant(String name) async {
    try {
      final response = await api.dio.post<Map<String, dynamic>>(
        '/merchants',
        data: {'name': name.trim()},
      );
      final id = response.data!['id'].toString();
      return await switchMerchant(id);
    } on DioException catch (e) {
      Get.snackbar('Création impossible', _message(e));
      return false;
    }
  }

  /// Charge toutes les pages d’une collection paginée.
  ///
  /// L’API plafonne `limit` à 200 : sans cette boucle, seuls les 200 premiers
  /// éléments étaient visibles sur les écrans de liste.
  Future<List<dynamic>> _fetchAll(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    const pageSize = 200;
    final rows = <dynamic>[];
    var offset = 0;
    while (true) {
      final response = await api.dio.get<List<dynamic>>(
        path,
        queryParameters: {...?query, 'offset': offset, 'limit': pageSize},
      );
      final page = response.data ?? const <dynamic>[];
      rows.addAll(page);
      if (page.length < pageSize) return rows;
      offset += pageSize;
    }
  }

  Product _product(Map<String, dynamic> row) => Product(
    id: row['id'].toString(),
    name: row['name'].toString(),
    category: (row['category_name'] ?? 'Sans catégorie').toString(),
    purchasePrice: _int(row['purchase_price']),
    salePrice: _int(row['sale_price']),
    quantity: _int(row['quantity']),
    alertThreshold: _int(row['stock_alert_threshold']),
    sku: (row['sku'] ?? '').toString(),
    imagePath: row['image']?['url']?.toString(),
  );

  Client _client(Map<String, dynamic> row, int purchases) => Client(
    id: row['id'].toString(),
    name: row['full_name'].toString(),
    phone: (row['phone'] ?? '').toString(),
    address: (row['address'] ?? '').toString(),
    notes: (row['notes'] ?? '').toString(),
    totalPurchases: purchases,
    outstandingBalance: _int(row['credit_balance']),
    lastActivity: DateTime.tryParse(row['created_at']?.toString() ?? ''),
  );

  Future<List<ClientTransaction>> _clientTransactions(
    List<Map<String, dynamic>> clients,
  ) async {
    final lists = await Future.wait(
      clients.map((row) async {
        final id = row['id'].toString();
        final rows = await _fetchAll('$merchantPath/clients/$id/credit-ledger');
        return rows.cast<Map<String, dynamic>>().map((raw) {
          final repayment = raw['entry_type'] == 'repayment';
          return ClientTransaction(
            id: raw['id'].toString(),
            clientId: id,
            type: repayment
                ? ClientTransactionType.repayment
                : ClientTransactionType.creditSale,
            amount: _int(raw['amount']),
            date: DateTime.parse(raw['occurred_at'].toString()),
            description:
                (raw['note'] ??
                        (repayment ? 'Remboursement' : 'Vente à crédit'))
                    .toString(),
            saleReference: raw['sale_id']?.toString(),
            dueDate: DateTime.tryParse(raw['due_date']?.toString() ?? ''),
            note: (raw['note'] ?? '').toString(),
            method: raw['payment_method'] == null
                ? null
                : _payment(raw['payment_method'].toString()).label,
          );
        }).toList();
      }),
    );
    return lists.expand((items) => items).toList();
  }

  Sale saleFromApi(Map<String, dynamic> row) {
    final lines = (row['lines'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(
          (line) => SaleLine(
            productId: line['product_id']?.toString() ?? '',
            productName: line['product_name'].toString(),
            quantity: _int(line['quantity']),
            unitPrice: _int(line['unit_sale_price']),
            purchasePrice: _int(line['unit_purchase_price']),
          ),
        )
        .toList();
    return Sale(
      receiptNumber: row['receipt_number'].toString(),
      date: DateTime.parse(row['sold_at'].toString()),
      paymentMethod: _payment(row['payment_method'].toString()),
      lines: lines,
      total: _int(row['total_amount']),
      discount: _int(row['discount_amount'] ?? 0),
      clientId: row['client_id']?.toString(),
      clientName: row['client_name']?.toString(),
    );
  }

  Expense _expense(Map<String, dynamic> row) => Expense(
    id: row['id'].toString(),
    description: row['label'].toString(),
    category: row['category'].toString(),
    amount: _int(row['amount']),
    date: DateTime.parse(row['spent_at'].toString()).toLocal(),
    note: (row['note'] ?? '').toString(),
  );

  StockMovement _movement(Map<String, dynamic> row) => StockMovement(
    id: row['id'].toString(),
    productId: row['product_id'].toString(),
    productName: row['product_name'].toString(),
    type: row['movement_type'] == 'entry'
        ? StockMovementType.entry
        : row['movement_type'] == 'loss'
        ? StockMovementType.loss
        : StockMovementType.exit,
    quantity: _int(row['quantity']),
    date: DateTime.parse(row['occurred_at'].toString()),
    note: (row['note'] ?? '').toString(),
  );

  static PaymentMethod _payment(String value) => switch (value) {
    'orange_money' => PaymentMethod.orangeMoney,
    'moov_money' => PaymentMethod.moovMoney,
    'credit' => PaymentMethod.credit,
    _ => PaymentMethod.cash,
  };

  static int _int(dynamic value) =>
      (num.tryParse(value.toString()) ?? 0).round();
  static String _message(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) return data['detail'].toString();
    return e.message ??
        'Impossible de joindre l’API. Vérifiez son adresse et son état.';
  }
}
