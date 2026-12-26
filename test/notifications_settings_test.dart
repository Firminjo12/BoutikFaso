import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/clients/models/client.dart';
import 'package:boutik_faso/modules/home/bindings/home_binding.dart';
import 'package:boutik_faso/modules/notifications/controllers/notifications_controller.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

Product _product(String id, String name, int quantity) => Product(
  id: id,
  name: name,
  category: 'Hygiène',
  purchasePrice: 300,
  salePrice: 400,
  quantity: quantity,
  alertThreshold: 5,
);

StockMovement _exit(String productId, DateTime date) => StockMovement(
  id: 'm-$productId',
  productId: productId,
  productName: productId,
  type: StockMovementType.exit,
  quantity: 1,
  date: date,
  note: '',
);

Future<void> _open(WidgetTester tester, String route) async {
  Get.toNamed<void>(route);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('notifications et paramètres', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    Get.reset();
    await ApiClient.instance.startLocalSession(merchantName: 'Wend Panga');
    HomeBinding().dependencies();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        initialRoute: AppRoutes.home,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final notifications = Get.find<NotificationsController>();
    expect(notifications.notifications, isEmpty);

    Get.find<ProductsController>().products.assignAll([
      _product('lait', 'Lait en poudre', 0),
      _product('savon', 'Savon BF', 3),
      _product('riz', 'Riz local', 40),
    ]);
    Get.find<StockController>().movements.assignAll([
      _exit('lait', now.subtract(const Duration(minutes: 22))),
      _exit('savon', now.subtract(const Duration(minutes: 8))),
    ]);
    final clients = Get.find<ClientsController>();
    clients.clients.assignAll(const [
      Client(
        id: 'a',
        name: 'Aminata Ouédraogo',
        phone: '70123456',
        totalPurchases: 15000,
        outstandingBalance: 15000,
      ),
      Client(
        id: 'b',
        name: 'Moussa Sawadogo',
        phone: '70654321',
        totalPurchases: 5000,
        outstandingBalance: 5000,
      ),
    ]);
    clients.transactions.assignAll([
      ClientTransaction(
        id: 'ta',
        clientId: 'a',
        type: ClientTransactionType.creditSale,
        amount: 15000,
        date: now.subtract(const Duration(days: 10)),
        description: 'Vente',
        dueDate: now.subtract(const Duration(days: 1)),
      ),
      // Échéance à venir : pas de rappel.
      ClientTransaction(
        id: 'tb',
        clientId: 'b',
        type: ClientTransactionType.creditSale,
        amount: 5000,
        date: now,
        description: 'Vente',
        dueDate: now.add(const Duration(days: 5)),
      ),
    ]);

    // Une opération enregistrée laisse une copie locale datée.
    final sync = Get.find<OfflineSyncService>();
    await sync.enqueue('client.update', {'id': 'a'});
    expect(sync.lastLocalSaveAt.value, isNotNull);
    await tester.pumpAndSettle();

    await _open(tester, AppRoutes.notifications);
    final titles = notifications.notifications.map((item) => item.title);
    expect(titles, [
      'Stock faible',
      'Rupture de stock',
      'Dette en retard',
      'Synchronisation en attente',
      'Sauvegarde effectuée',
    ]);
    expect(find.text('5 notifications'), findsOneWidget);
    expect(find.text('Savon BF : 3 unités · il y a 8 min'), findsOneWidget);
    expect(find.text('Aminata : 15 000 FCFA · hier'), findsOneWidget);
    expect(find.text('Locale'), findsOneWidget);

    // « Voir » ouvre la fiche concernée et marque la notification lue.
    await tester.tap(find.text('Dette en retard'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.debtDetail);
    expect(notifications.unreadCount, 4);
    Get.back<void>();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tout lire'));
    await tester.pumpAndSettle();
    expect(notifications.unreadCount, 0);
    expect(find.text('Tout lire'), findsNothing);

    await _open(tester, AppRoutes.settings);
    expect(find.text('Wend Panga'), findsOneWidget);
    expect(find.text('En ligne · 1 opération en attente'), findsOneWidget);
    expect(find.textContaining('Dernière copie locale : '), findsOneWidget);
    expect(find.text('Vider le panier'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await Get.delete<OfflineSyncService>(force: true);
    Get.reset();
  });
}
