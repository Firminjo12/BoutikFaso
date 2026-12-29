// Parcours complet contre un vrai serveur de développement, sur une base
// jetable. Ignoré par défaut :
//
//   flutter test test/server_e2e_test.dart \
//     --dart-define=LOCAL_ONLY_MODE=false \
//     --dart-define=API_BASE_URL=http://127.0.0.1:8766 \
//     --dart-define=E2E_VALIDATE=/chemin/valider.sh
//
// E2E_VALIDATE : commande qui valide le dossier, comme l’administration.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/modules/auth/controllers/auth_controller.dart';
import 'package:boutik_faso/modules/cashier/controllers/cart_controller.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/clients/models/client.dart';
import 'package:boutik_faso/modules/expenses/controllers/expenses_controller.dart';
import 'package:boutik_faso/modules/notifications/controllers/notifications_controller.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/shop/controllers/shop_controller.dart';
import 'package:boutik_faso/modules/shop/models/shop_application.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

import 'shop_test_helpers.dart';

const _validate = String.fromEnvironment('E2E_VALIDATE');

/// Coupe Internet, ou perd la réponse après que le serveur l’a traitée.
class _Network extends Interceptor {
  bool offline = false;
  String? loseAnswerOf;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!offline) return handler.next(options);
    handler.reject(
      DioException.connectionError(requestOptions: options, reason: 'coupé'),
    );
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (response.requestOptions.path != loseAnswerOf) {
      return handler.next(response);
    }
    loseAnswerOf = null;
    handler.reject(
      DioException(
        requestOptions: response.requestOptions,
        type: DioExceptionType.receiveTimeout,
      ),
    );
  }
}

Future<void> until(bool Function() ready, String what) async {
  for (var i = 0; i < 100; i++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('Toujours en attente : $what');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'inscription, dossier, ventes, hors ligne et compte',
    () async {
      HttpOverrides.global = null;
      FlutterSecureStorage.setMockInitialValues({});
      Get.testMode = true;
      AppDataBinding().dependencies();
      final network = _Network();
      ApiClient.instance.dio.interceptors.add(network);
      final auth = Get.put(AuthController());
      final remote = Get.find<RemoteDataController>();
      final shop = Get.find<ShopController>();
      final sync = Get.find<OfflineSyncService>();
      final products = Get.find<ProductsController>();
      final clients = Get.find<ClientsController>();
      final sales = Get.find<SalesController>();
      final stock = Get.find<StockController>();
      final expenses = Get.find<ExpensesController>();
      final alerts = Get.find<NotificationsController>();
      final cart = Get.find<CartController>();
      final digits = '${DateTime.now().millisecondsSinceEpoch}'.substring(7);
      final phone = '70$digits';
      Product rice() => products.products.firstWhere((p) => p.name == 'Riz');

      // Compte, puis dossier avec ses photos.
      auth.isRegister.value = true;
      await auth.submit(
        identifier: phone,
        password: 'Commerce-Essai-27!',
        fullName: 'Awa Essai',
      );
      expect(auth.errorMessage.value, '');
      expect(shop.status.value, ShopStatus.none);
      await remote.loadFromServer();
      expect(remote.activeUserName.value, 'Awa Essai');
      await shop.saveShopInfo(
        name: 'Chez Awa',
        activity: 'Boutique de quartier',
        phone: phone,
        city: 'Ouagadougou',
        district: 'Gounghin',
        landmark: '',
        storefront: testPhoto,
      );
      await shop.saveIdentity(
        number: 'B12345678',
        fullName: 'Awa Essai',
        recto: testPhoto,
        verso: testPhoto,
      );
      expect(await shop.submit(), isNull);
      await remote.loadFromServer();
      expect(shop.status.value, ShopStatus.pending);
      expect(products.categories, isEmpty);

      // Catalogue ouvert avant la validation ; une réponse perdue ne crée pas
      // de doublon.
      network.loseAnswerOf = '/sync/push';
      products.saveProduct(
        Product(
          id: 'local-1',
          name: 'Riz',
          category: 'Vivres',
          purchasePrice: 400,
          salePrice: 500,
          quantity: 10,
          alertThreshold: 3,
          description: 'Sac',
          imageBytes: testPhoto,
          imageFilename: 'riz.png',
        ),
      );
      await until(
        () => products.products.any((p) => p.imagePath != null),
        'photo envoyée',
      );
      expect(products.products, hasLength(1));
      expect(rice().description, 'Sac');
      expect(sync.pendingCount.value, 0);

      final done = await Process.run(_validate, const []);
      expect(done.exitCode, 0, reason: '${done.stderr}');
      await remote.refresh();
      expect(shop.status.value, ShopStatus.validated);
      expect(shop.validatedAt.value, isNotNull);

      // Vente payée, client, vente à crédit avec échéance, remboursement.
      Future<Sale?> sell(int units, CheckoutPayment payment) {
        cart.quantities[rice().id] = units;
        return sales.completeSale(payment);
      }

      final paid = await sell(
        2,
        const CheckoutPayment(method: PaymentMethod.cash, amountReceived: 2000),
      );
      expect(paid!.receiptNumber, 'BF-0001');
      expect(paid.changeDue, 1000);
      expect(rice().quantity, 8);
      network.loseAnswerOf = '/sync/push';
      expect(clients.addClient(name: 'Moussa', phone: '76001122'), isTrue);
      await until(
        () => sync.pendingCount.value == 0 && clients.clients.length == 1,
        'client créé une seule fois',
      );
      await sync.syncNow();
      final due = DateTime.now().add(const Duration(days: 7));
      final credit = await sell(
        3,
        CheckoutPayment(
          method: PaymentMethod.credit,
          clientId: clients.clients.single.id,
          dueDate: due,
          note: 'Paie samedi',
        ),
      );
      expect(credit!.dueDate!.day, due.day);
      expect(credit.note, 'Paie samedi');
      expect(clients.clients.single.outstandingBalance, 1500);
      final debt = clients.debtOf(clients.clients.single);
      expect(debt.status, DebtStatus.unpaid);
      expect(debt.dueDate!.day, due.day);
      clients.recordRepayment(
        clientId: clients.clients.single.id,
        amount: 500,
        method: 'Espèces',
        note: '',
      );
      await until(
        () => clients.transactions.length == 2 && !remote.loading.value,
        'remboursement',
      );
      await remote.loadFromServer();
      expect(clients.clients.single.outstandingBalance, 1000);
      expenses.addExpense(
        description: 'Taxi',
        category: 'Transport',
        amount: 700,
        date: DateTime.now(),
      );
      await until(
        () => expenses.expenses.single.id.length == 36,
        'dépense enregistrée',
      );

      // Hors ligne : mouvement et vente gardés, puis envoyés.
      network.offline = true;
      expect(
        stock.recordMovement(
          productId: rice().id,
          type: StockMovementType.loss,
          quantity: 1,
          note: 'Sac percé',
        ),
        isTrue,
      );
      await until(() => sync.pendingCount.value == 1, 'mouvement en file');
      final offline = await sell(
        2,
        const CheckoutPayment(method: PaymentMethod.cash),
      );
      expect(offline!.pending, isTrue);
      expect(sync.pendingCount.value, 2);
      expect(rice().quantity, 2);
      await remote.loadFromServer(); // Copie locale, opérations rejouées.
      expect(rice().quantity, 2);
      network.offline = false;
      await sync.synchronize();
      await until(
        () => sync.pendingCount.value == 0 && !sync.syncing.value,
        'file envoyée',
      );
      expect(sync.lastError.value, '');
      expect(rice().quantity, 2);
      expect(sales.sales, hasLength(3));
      expect(sales.sales.every((sale) => !sale.pending), isTrue);

      // Photo retirée sans Internet : elle disparaît aussi du serveur.
      expect(rice().imagePath, isNotNull);
      network.offline = true;
      products.saveProduct(rice().copyWith(clearImage: true));
      await until(() => sync.pendingCount.value == 1, 'retrait en file');
      await remote.loadFromServer(); // Copie locale : la photo reste retirée.
      expect(rice().imagePath, isNull);
      network.offline = false;
      await sync.synchronize();
      await until(
        () => sync.pendingCount.value == 0 && !sync.syncing.value,
        'photo retirée du serveur',
      );
      await remote.loadFromServer();
      expect(rice().imagePath, isNull);

      // Ventes annulées : stock et dette reviennent, plus rien n’est compté.
      final debtor = clients.clients.single.id;
      final spent = clients.clients.single.totalPurchases;
      final history = clients.transactions.length;
      for (final payment in [
        const CheckoutPayment(method: PaymentMethod.cash),
        CheckoutPayment(method: PaymentMethod.credit, clientId: debtor),
      ]) {
        final mistake = await sell(1, payment);
        expect(rice().quantity, 1);
        expect(sales.canVoid(mistake!), isTrue);
        expect(await sales.voidSale(mistake), isNull);
        expect(remote.error.value, '');
        expect(sales.isVoided(mistake), isTrue);
        expect(sales.canVoid(sales.sales.first), isFalse);
        expect(rice().quantity, 2);
      }
      expect(clients.clients.single.outstandingBalance, 1000);
      expect(clients.clients.single.totalPurchases, spent);
      expect(clients.transactions, hasLength(history));
      expect(
        stock.movements.where((m) => m.type == StockMovementType.reversal),
        hasLength(2),
      );
      // Vente à crédit déjà remboursée en partie : refusée.
      expect(
        await sales.voidSale(sales.sales.firstWhere((s) => s.total == 1500)),
        contains('déjà remboursé'),
      );

      // Alerte de stock lue : l’état revient du serveur.
      await alerts.loadRead();
      final low = alerts.notifications.firstWhere(
        (item) => item.kind == NotificationKind.lowStock,
      );
      expect(low.read, isFalse);
      alerts.markRead(low);
      await Future<void>.delayed(const Duration(seconds: 1));
      await alerts.loadRead();
      expect(
        alerts.notifications.firstWhere((item) => item.id == low.id).read,
        isTrue,
      );

      // Opération refusée, puis abandonnée.
      await sync.enqueue('stock.movement', {
        'product_id': rice().id,
        'movement_type': 'exit',
        'quantity': 999,
      });
      await until(() => sync.conflicts.value == 1, 'conflit');
      expect(
        sync.pendingOperations.single['message'],
        contains('Stock insuffisant'),
      );
      await sync.discard(
        sync.pendingOperations.single['operation_id'].toString(),
      );
      expect(sync.pendingCount.value, 0);
      expect(rice().quantity, 2);

      // Boutique et compte.
      expect(await auth.updateShop(name: 'Awa Plus', address: 'Pissy'), isNull);
      expect(remote.activeMerchantName.value, 'Awa Plus');
      expect(shop.changesPending.value, isTrue);
      expect(
        await auth.updateAccount(
          fullName: 'Awa E.',
          phone: phone,
          currentPassword: 'faux',
          newPassword: 'Autre-Essai-28!',
        ),
        'Le mot de passe actuel est incorrect.',
      );
      expect(
        await auth.updateAccount(
          fullName: 'Awa E.',
          phone: phone,
          currentPassword: 'Commerce-Essai-27!',
          newPassword: 'Autre-Essai-28!',
        ),
        isNull,
      );
      expect(remote.activeUserName.value, 'Awa E.');
      final accounts = ApiClient.instance.offlineAccounts;
      expect(await accounts.verify(phone, 'Commerce-Essai-27!'), isNull);
      expect(await accounts.verify(phone, 'Autre-Essai-28!'), isNotNull);

      // Reconnexion : tout revient du serveur.
      await auth.logout();
      await auth.submit(identifier: phone, password: 'Autre-Essai-28!');
      expect(auth.errorMessage.value, '');
      await remote.loadFromServer();
      expect(remote.error.value, '');
      expect(rice().quantity, 2);
      expect(sales.sales, hasLength(5));
      expect(sales.sales.where((sale) => sale.voided), hasLength(2));
      expect(clients.clients.single.outstandingBalance, 1000);
      expect(expenses.expenses.single.amount, 700);

      // Un plat se vend sans quantité, en ligne puis hors ligne.
      products.saveProduct(
        const Product(
          id: 'local-2',
          name: 'Riz gras',
          category: 'Plats',
          purchasePrice: 600,
          salePrice: 1000,
          quantity: 0,
          alertThreshold: 5,
          trackStock: false,
        ),
      );
      Product dish() =>
          products.products.firstWhere((p) => p.name == 'Riz gras');
      await until(
        () => dish().id.length == 36 && !remote.loading.value,
        'plat créé',
      );
      await remote.loadFromServer();
      expect(dish().trackStock, isFalse);
      expect(products.categories, ['Plats', 'Vivres']);
      cart.quantities[dish().id] = 12;
      final meals = await sales.completeSale(
        const CheckoutPayment(method: PaymentMethod.cash),
      );
      expect(meals!.total, 12000);
      network.offline = true;
      cart.quantities[dish().id] = 5;
      final later = await sales.completeSale(
        const CheckoutPayment(method: PaymentMethod.cash),
      );
      expect(later!.pending, isTrue);
      network.offline = false;
      await sync.synchronize();
      await until(() => sync.pendingCount.value == 0, 'plats envoyés');
      await remote.loadFromServer();
      expect(sales.sales, hasLength(7));
      expect(
        stock.movements.where((item) => item.productId == dish().id),
        isEmpty,
      );
      sync.onClose();
    },
    skip: _validate.isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
