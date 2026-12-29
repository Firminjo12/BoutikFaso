import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../modules/cashier/controllers/cart_controller.dart';
import '../../modules/clients/controllers/clients_controller.dart';
import '../../modules/clients/models/client.dart';
import '../../modules/expenses/controllers/expenses_controller.dart';
import '../../modules/expenses/models/expense.dart';
import '../../modules/notifications/controllers/notifications_controller.dart';
import '../../modules/products/controllers/products_controller.dart';
import '../../modules/products/models/product.dart';
import '../../modules/sales/controllers/sales_controller.dart';
import '../../modules/sales/models/sale.dart';
import '../../modules/shop/controllers/shop_controller.dart';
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

  /// Dernier état reçu du serveur : compte, boutique, curseur et, pour chaque
  /// collection, les lignes par identifiant.
  Map<String, dynamic>? _server;
  String? _serverScope;
  Future<void> _refreshTail = Future<void>.value();

  static const _collections = [
    'categories',
    'products',
    'clients',
    'sales',
    'credit_entries',
    'expenses',
    'stock_movements',
  ];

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
    _server = null;
    _serverScope = null;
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
    final generation = _loadGeneration;
    loading.value = true;
    error.value = '';
    try {
      await refresh(force: true);
    } catch (e) {
      if (generation != _loadGeneration) return;
      error.value = e is DioException ? ApiClient.messageOf(e) : e.toString();
      final restored = await _restoreSnapshot();
      if (!restored) Get.snackbar('Erreur de synchronisation', error.value);
    } finally {
      loading.value = false;
    }
  }

  /// Lit les changements depuis la dernière lecture. Les écrans ne sont mis à
  /// jour que s’il y en a, ou si [force] demande d’effacer un état provisoire.
  Future<void> refresh({bool force = false}) async {
    // Une lecture à la fois : elles partagent le même curseur.
    final previous = _refreshTail;
    final done = Completer<void>();
    _refreshTail = done.future;
    await previous;
    try {
      await _refresh(force);
    } finally {
      done.complete();
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final data = (await api.dio.get<dynamic>(
      path,
      queryParameters: query,
    )).data;
    return data is Map ? data.cast<String, dynamic>() : {};
  }

  Future<void> _refresh(bool force) async {
    final generation = _loadGeneration;
    final merchantId = await api.merchantId ?? '';
    final me = await _get('/me');
    if (generation != _loadGeneration) return;
    final userId = me['user']?['id']?.toString() ?? '';
    if (userId.isNotEmpty) await api.setAccountId(userId);
    if (merchantId.isEmpty) {
      // Compte sans boutique : seul le nom est utile à l’accueil.
      await _showUser(me);
      return;
    }
    api.selectMerchant(merchantId);
    final scope = await _cacheKey(merchantId);
    final shop = await _get('/merchants/$merchantId');
    final status = shop['status']?.toString();
    final application = me['role'] == 'owner' && status != 'none'
        ? await _get('/merchants/$merchantId/application')
        : <String, dynamic>{};
    final list = (await api.dio.get<dynamic>('/me/merchants')).data;

    final known =
        (_serverScope == scope ? _server : await _readCache(scope)) ?? {};
    final header = {
      'me': me,
      'shop': shop,
      'application': application,
      'merchants': list is List ? list : const <dynamic>[],
    };
    // Rôle ou état du dossier changé : d’autres données deviennent visibles.
    final access = '${me['role']}/$status';
    final previous = known['access'] == access ? known : <String, dynamic>{};
    final data = <String, dynamic>{
      ...header,
      'access': access,
      for (final name in _collections)
        name: {...?(previous[name] as Map?)?.cast<String, dynamic>()},
    };
    var changed = header.entries.any(
      (entry) => jsonEncode(entry.value) != jsonEncode(previous[entry.key]),
    );
    var cursor = previous['cursor']?.toString();
    // Le catalogue s’ouvre à l’envoi du dossier.
    while (status != 'none') {
      final page = await _get('/sync/pull', {'cursor': ?cursor, 'limit': 500});
      for (final name in _collections) {
        final rows = data[name] as Map<String, dynamic>;
        for (final row in page[name] as List? ?? const []) {
          final id = (row as Map)['id'].toString();
          if (jsonEncode(rows[id]) == jsonEncode(row)) continue;
          rows[id] = row;
          changed = true;
        }
      }
      final next = page['next_cursor']?.toString() ?? '';
      if (next.isEmpty) break;
      cursor = next;
      if (page['has_more'] != true) break;
    }
    // Déconnexion ou changement de boutique pendant la lecture.
    if (generation != _loadGeneration || await api.merchantId != merchantId) {
      return;
    }
    data['cursor'] = cursor;
    _server = data;
    _serverScope = scope;
    if (changed) {
      await api.storage.write(key: scope, value: jsonEncode(data));
    }
    if (changed || force) await _apply(data, merchantId);
    if (Get.isRegistered<NotificationsController>() && status != null) {
      await Get.find<NotificationsController>().loadRead();
    }
  }

  Future<void> _showUser(Map<String, dynamic> me) async {
    activeUserName.value = (me['user']?['full_name'] ?? '').toString();
    activeUserPhone.value = (me['user']?['phone'] ?? '').toString();
    activeRole.value = (me['role'] ?? '').toString();
    await api.updateLocalProfile({
      'user_name': activeUserName.value,
      'user_phone': activeUserPhone.value,
    });
  }

  Future<Map<String, dynamic>?> _readCache(String key) async {
    final raw = await api.storage.read(key: key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _restoreSnapshot() async {
    final merchantId = await api.merchantId;
    if (merchantId == null || merchantId.isEmpty) return false;
    final data = await _readCache(await _cacheKey(merchantId));
    if (data == null) return false;
    try {
      await _apply(data, merchantId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Remplit les écrans, puis rejoue les opérations encore en file.
  Future<void> _apply(Map<String, dynamic> data, String merchantId) async {
    Map<String, dynamic> object(String key) =>
        (data[key] as Map?)?.cast<String, dynamic>() ?? {};
    // Du plus récent au plus ancien quand [date] est donnée, sinon par nom.
    List<Map<String, dynamic>> rows(String key, {String? date, String? name}) {
      final list = [
        for (final row in object(key).values)
          if ((row as Map)['status'] != 'archived' && row['is_voided'] != true)
            row.cast<String, dynamic>(),
      ];
      if (date != null) {
        list.sort((a, b) => '${b[date]}'.compareTo('${a[date]}'));
      }
      if (name != null) {
        list.sort(
          (a, b) =>
              '${a[name]}'.toLowerCase().compareTo('${b[name]}'.toLowerCase()),
        );
      }
      return list;
    }

    final shop = object('shop');
    final categories = rows('categories', name: 'name');
    final saleRows = rows('sales', date: 'sold_at');
    activeMerchantId.value = merchantId;
    activeMerchantName.value = (shop['name'] ?? '').toString();
    activeMerchantAddress.value = (shop['address'] ?? '').toString();
    if (data['me'] != null) await _showUser(object('me'));
    merchants.assignAll(
      (data['merchants'] as List? ?? const []).cast<Map<String, dynamic>>(),
    );
    categoryIds
      ..clear()
      ..addEntries(
        categories.map(
          (row) => MapEntry(row['name'].toString(), row['id'].toString()),
        ),
      );
    if (Get.isRegistered<ShopController>()) {
      await Get.find<ShopController>().applyServer(shop, object('application'));
    }
    if (Get.isRegistered<ProductsController>()) {
      final products = Get.find<ProductsController>();
      products.categories.assignAll(
        categories.map((row) => row['name'].toString()),
      );
      products.products.assignAll(rows('products', name: 'name').map(_product));
    }
    if (Get.isRegistered<ClientsController>()) {
      final clients = Get.find<ClientsController>();
      final ledger = _clientTransactions(
        rows('credit_entries', date: 'occurred_at'),
        saleRows,
      );
      final purchases = <String, int>{};
      for (final sale in saleRows.where((sale) => !_voided(sale))) {
        final id = sale['client_id']?.toString();
        if (id == null) continue;
        purchases[id] = (purchases[id] ?? 0) + _int(sale['total_amount']);
      }
      clients.clients.assignAll(
        rows(
          'clients',
          name: 'full_name',
        ).map((row) => _client(row, purchases[row['id'].toString()] ?? 0)),
      );
      clients.transactions.assignAll(ledger);
      if (clients.selectedClient == null) {
        clients.selectedClientId.value = clients.clients.firstOrNull?.id ?? '';
      }
    }
    if (Get.isRegistered<SalesController>()) {
      Get.find<SalesController>().sales.assignAll(saleRows.map(saleFromApi));
    }
    if (Get.isRegistered<ExpensesController>()) {
      Get.find<ExpensesController>().expenses.assignAll(
        rows('expenses', date: 'spent_at').map(_expense),
      );
    }
    if (Get.isRegistered<StockController>()) {
      Get.find<StockController>().movements.assignAll(
        rows('stock_movements', date: 'occurred_at').map(_movement),
      );
    }
    // Les contrôleurs viennent d’être réinitialisés : tout est à rejouer.
    if (Get.isRegistered<OfflineSyncService>()) {
      Get.find<OfflineSyncService>().appliedInMemory.clear();
    }
    await _reapplyQueuedChanges(merchantId);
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
              trackStock: payload['track_stock'] != false,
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
              trackStock: payload['track_stock'] as bool?,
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
      _loadGeneration++;
      api.selectMerchant(id);
      await loadFromServer();
      return true;
    } on DioException catch (e) {
      Get.snackbar('Changement impossible', ApiClient.messageOf(e));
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
      Get.snackbar('Création impossible', ApiClient.messageOf(e));
      return false;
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
    // Absent des données gardées par une ancienne version.
    trackStock: row['track_stock'] != false,
    sku: (row['sku'] ?? '').toString(),
    description: (row['description'] ?? '').toString(),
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

  static bool _voided(Map<String, dynamic> sale) => sale['status'] == 'voided';

  /// Carnet de crédit, plus les achats payés des clients connus. Une vente
  /// annulée n’y figure plus : sa dette et l’écriture inverse se compensent.
  List<ClientTransaction> _clientTransactions(
    List<Map<String, dynamic>> ledger,
    List<Map<String, dynamic>> sales,
  ) {
    final receipts = {
      for (final sale in sales)
        sale['id'].toString(): sale['receipt_number'].toString(),
    };
    final voided = {
      for (final sale in sales)
        if (_voided(sale)) sale['id'].toString(),
    };
    return [
      for (final raw in ledger)
        if (!voided.contains(raw['sale_id']?.toString()))
          ClientTransaction(
            id: raw['id'].toString(),
            clientId: raw['client_id'].toString(),
            type: const {'repayment', 'reversal'}.contains(raw['entry_type'])
                ? ClientTransactionType.repayment
                : ClientTransactionType.creditSale,
            amount: _int(raw['amount']),
            date: DateTime.parse(raw['occurred_at'].toString()).toLocal(),
            description:
                (raw['note'] ??
                        (raw['entry_type'] == 'repayment'
                            ? 'Remboursement'
                            : 'Vente à crédit'))
                    .toString(),
            saleReference: receipts[raw['sale_id']?.toString()],
            dueDate: DateTime.tryParse(raw['due_date']?.toString() ?? ''),
            note: (raw['note'] ?? '').toString(),
            method: raw['payment_method'] == null
                ? null
                : _payment(raw['payment_method'].toString()).label,
          ),
      for (final sale in sales)
        if (sale['client_id'] != null &&
            !_voided(sale) &&
            _int(sale['paid_amount'] ?? 0) > 0)
          ClientTransaction(
            id: '${sale['id']}-paid',
            clientId: sale['client_id'].toString(),
            type: ClientTransactionType.paidSale,
            amount: _int(sale['paid_amount']),
            date: DateTime.parse(sale['sold_at'].toString()).toLocal(),
            description:
                'Achat payé · ${_payment(sale['payment_method'].toString()).label}',
            saleReference: sale['receipt_number'].toString(),
          ),
    ];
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
      id: row['id'].toString(),
      voided: _voided(row),
      receiptNumber: row['receipt_number'].toString(),
      date: DateTime.parse(row['sold_at'].toString()).toLocal(),
      paymentMethod: _payment(row['payment_method'].toString()),
      lines: lines,
      total: _int(row['total_amount']),
      discount: _int(row['discount_amount'] ?? 0),
      clientId: row['client_id']?.toString(),
      clientName: row['client_name']?.toString(),
      dueDate: DateTime.tryParse(row['due_date']?.toString() ?? ''),
      note: (row['note'] ?? '').toString(),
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
    type: switch (row['movement_type']) {
      'entry' => StockMovementType.entry,
      'reversal' => StockMovementType.reversal,
      'loss' => StockMovementType.loss,
      _ => StockMovementType.exit,
    },
    quantity: _int(row['quantity']),
    date: DateTime.parse(row['occurred_at'].toString()).toLocal(),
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
}
