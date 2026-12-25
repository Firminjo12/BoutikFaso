import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/cashier/controllers/cart_controller.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';

const _rice = Product(
  id: '11111111-1111-4111-8111-111111111111',
  name: 'Riz local · 5 kg',
  category: 'Vivres',
  purchasePrice: 2800,
  salePrice: 3500,
  quantity: 25,
  alertThreshold: 5,
);
const _water = Product(
  id: '22222222-2222-4222-8222-222222222222',
  name: 'Eau · 1,5 litre',
  category: 'Boissons',
  purchasePrice: 350,
  salePrice: 500,
  quantity: 3,
  alertThreshold: 1,
);

ProductsController get _products => Get.find();
SalesController get _sales => Get.find();
CartController get _cart => Get.find();

Future<void> _start(WidgetTester tester, Size size) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  Get.reset();
  await ApiClient.instance.startLocalSession(merchantName: 'Test');
  AppDataBinding().dependencies();
  _products.products.addAll(const [_rice, _water]);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: AppTheme.light,
      initialRoute: AppRoutes.sales,
      getPages: AppPages.pages,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  await Get.delete<OfflineSyncService>(force: true);
  Get.reset();
}

void main() {
  // Les largeurs de texte doivent être celles de l’application.
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  testWidgets('mobile : panier, paiement, confirmation, reçu', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await _start(tester, const Size(393, 852));
    expect(find.text('Votre panier est prêt'), findsNothing);
    for (final (name, count) in [(_rice.name, 2), (_water.name, 4)]) {
      for (var i = 0; i < count; i++) {
        await _tap(tester, find.text(name));
      }
    }
    // Trois bouteilles en stock : la quatrième est refusée.
    expect(_cart.itemCount, 5);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await _tap(tester, find.text('Voir le panier · 8 500 FCFA'));
    expect(find.text('5 unités · 2 produits'), findsOneWidget);
    await _tap(tester, find.text('−').first);
    expect(find.text('4 unités · 2 produits'), findsOneWidget);
    await _tap(tester, find.text('+').first);
    await _tap(tester, find.text('Valider la vente'));

    await tester.enterText(find.byType(TextField), '8000');
    await tester.pumpAndSettle();
    expect(find.text('Le montant reçu doit couvrir le total.'), findsOneWidget);
    await _tap(tester, find.text('Confirmer le paiement'));
    expect(_sales.sales, isEmpty);
    await tester.enterText(find.byType(TextField), '10000');
    await tester.pumpAndSettle();
    expect(find.text('10 000'), findsOneWidget);
    expect(find.text('1 500 FCFA'), findsOneWidget);
    await _tap(tester, find.text('Confirmer le paiement'));

    expect(Get.currentRoute, AppRoutes.saleConfirmation);
    expect(find.text('Espèces · 5 unités · 2 produits'), findsOneWidget);
    expect(_products.productById(_rice.id)!.quantity, 23);
    expect(_products.productById(_water.id)!.quantity, 0);
    expect(_cart.itemCount, 0);

    await _tap(tester, find.text('Voir le reçu'));
    expect(find.text('Reçu #BF-0001'), findsOneWidget);
    expect(find.text('TOTAL : 8 500 FCFA'), findsOneWidget);
    await _tap(tester, find.text('Partager le reçu'));
    expect(copied, contains('Monnaie rendue : 1 500 FCFA'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Nouvelle vente'));
    expect(Get.currentRoute, AppRoutes.sales);
    await _finish(tester);
  });

  testWidgets('mobile : vente à crédit depuis le paiement', (tester) async {
    await _start(tester, const Size(393, 852));
    final clients = Get.find<ClientsController>();
    clients.addClient(name: 'Fatou Kaboré', phone: '70881952');
    await tester.pumpAndSettle();
    await _tap(tester, find.text(_rice.name));
    await _tap(tester, find.text('Voir le panier · 3 500 FCFA'));
    await _tap(tester, find.text('Valider la vente'));
    await _tap(tester, find.text('Vente à crédit'));
    await _tap(tester, find.text('Choisir'));
    await _tap(tester, find.text('Confirmer le crédit'));
    expect(_sales.sales.single.paymentMethod, PaymentMethod.credit);
    expect(clients.clients.single.outstandingBalance, 3500);
    expect(find.text('Dette créée'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('ordinateur : remise, vente et redémarrage', (tester) async {
    await _start(tester, const Size(1440, 1024));
    await _tap(tester, find.text(_rice.name));
    await _tap(tester, find.text(_rice.name).first);
    expect(find.text('Valider · 7 000 FCFA'), findsOneWidget);
    final panelFields = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(TextField),
    );
    await tester.enterText(panelFields.first, '8000');
    await tester.pumpAndSettle();
    expect(find.text('La remise dépasse le sous-total.'), findsOneWidget);
    await tester.enterText(panelFields.first, '500');
    await tester.enterText(panelFields.last, '10000');
    await tester.pumpAndSettle();
    expect(find.text('3 500 FCFA'), findsWidgets);
    await _tap(tester, find.text('Valider · 6 500 FCFA'));
    expect(find.text('Vente #BF-0001'), findsNothing);
    expect(find.textContaining('Vente #BF-0001'), findsOneWidget);
    await _tap(tester, find.text('Voir le reçu'));
    expect(find.textContaining('Remise : 500 FCFA'), findsOneWidget);
    await _tap(tester, find.text('Nouvelle vente'));
    expect(Get.currentRoute, AppRoutes.sales);
    expect(find.text('#BF-0002'), findsOneWidget);
    expect(_cart.discount.value, 0);

    // Même état qu’après une fermeture : seule la file locale subsiste.
    Get.find<OfflineSyncService>().appliedInMemory.clear();
    _products.products.assignAll(const [_rice, _water]);
    _sales.sales.clear();
    Get.find<StockController>().movements.clear();
    await Get.find<RemoteDataController>().loadFromServer();
    await tester.pumpAndSettle();
    final sale = _sales.sales.single;
    expect(sale.receiptNumber, 'BF-0001');
    expect((sale.total, sale.discount, sale.changeDue), (6500, 500, 3500));
    expect(_products.productById(_rice.id)!.quantity, 23);
    expect(Get.find<StockController>().movements.single.quantity, 2);
    await _finish(tester);
  });
}
