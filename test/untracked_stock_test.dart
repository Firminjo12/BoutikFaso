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
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/shop/models/shop_application.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

import 'shop_test_helpers.dart';

ProductsController get _products => Get.find();
StockController get _stock => Get.find();

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  test('type d’activité : exemples sans accents et saisie libre', () {
    expect(ShopRules.activitySuggestions('metiq'), ['Cosmétiques et beauté']);
    expect(ShopRules.activitySuggestions('Restaurant'), isEmpty);
    expect(ShopRules.cleanActivity(' restaurant '), 'Restaurant');
    expect(
      ShopRules.cleanActivity('Vente  de volailles'),
      'Vente de volailles',
    );
  });

  for (final (name, size) in [
    ('mobile', const Size(393, 852)),
    ('petit écran', const Size(360, 640)),
    ('ordinateur', const Size(1440, 1024)),
  ]) {
    testWidgets('première catégorie, plat sans stock, vente ($name)', (
      tester,
    ) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      Get.reset();
      await ApiClient.instance.startLocalSession(merchantName: 'Test');
      AppDataBinding().dependencies();
      expect(_products.categories, isEmpty);

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.light,
          initialRoute: AppRoutes.products,
          getPages: AppPages.pages,
        ),
      );
      await tester.pumpAndSettle();
      await tap(find.textContaining('Ajouter').first);

      // Sans catégorie, le formulaire dit quoi faire.
      expect(find.text('Créez votre première catégorie'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'Riz gras');
      await tester.pumpAndSettle();
      await tap(find.text('Enregistrer le produit'));
      expect(find.text('Créez d’abord une catégorie'), findsOneWidget);
      await tap(find.text('Créez votre première catégorie'));
      await tap(find.text('Nouvelle catégorie…').last);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Plats',
      );
      await tap(find.text('Créer'));
      expect(_products.categories, ['Plats']);

      // Sans suivi, les champs de quantité disparaissent.
      expect(find.text('Quantité initiale'), findsOneWidget);
      await tap(find.text('Suivre le stock'));
      expect(find.text('Quantité initiale'), findsNothing);
      expect(find.text('Seuil d’alerte'), findsNothing);
      await tester.enterText(fields.at(2), '1000');
      await tester.pumpAndSettle();
      await tap(find.text('Enregistrer le produit'));
      expect(find.textContaining('ans suivi de stock'), findsWidgets);
      final dish = _products.products.single;
      expect((dish.trackStock, dish.salePrice), (false, 1000));
      expect(_stock.outOfStockProducts, 0);
      expect(_stock.alertProducts, isEmpty);

      Get.toNamed<void>(AppRoutes.productDetails, arguments: dish);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Modifier'),
        100,
        scrollable: find
            .ancestor(
              of: find.text('Prix de vente'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Ajouter du stock'), findsNothing);
      expect(find.text('Stock disponible'), findsNothing);
      expect(find.text('Modifier'), findsOneWidget);

      // Vendu sans limite ni mouvement, y compris après un redémarrage.
      final cart = Get.find<CartController>();
      for (var i = 0; i < 30; i++) {
        expect(cart.addProduct(dish), isTrue);
      }
      final sale = await settle(
        tester,
        Get.find<SalesController>().completeSale(
          const CheckoutPayment(method: PaymentMethod.cash),
        ),
      );
      expect(sale!.total, 30000);
      expect(_stock.movements, isEmpty);
      expect(
        _stock.recordMovement(
          productId: dish.id,
          type: StockMovementType.entry,
          quantity: 1,
          note: '',
        ),
        isFalse,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await Get.delete<OfflineSyncService>(force: true);
      Get.reset();
      AppDataBinding().dependencies();
      await settle(tester, Get.find<RemoteDataController>().loadFromServer());
      expect(_products.products.single.trackStock, isFalse);
      expect(Get.find<SalesController>().sales, hasLength(1));
      expect(_stock.movements, isEmpty);
      await Get.delete<OfflineSyncService>(force: true);
      Get.reset();
    });
  }

  test('réactiver le suivi garde le stock déjà compté', () {
    const rice = Product(
      id: 'p1',
      name: 'Riz',
      category: 'Vivres',
      purchasePrice: 400,
      salePrice: 500,
      quantity: 8,
      alertThreshold: 5,
    );
    final free = rice.copyWith(trackStock: false);
    expect((free.stockUnits, free.canSell(99)), (0, true));
    final again = free.copyWith(trackStock: true);
    expect((again.stockUnits, again.canSell(9)), (8, false));
  });
}
