import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

void main() {
  for (final (name, size) in [
    ('mobile', const Size(393, 852)),
    ('ordinateur', const Size(1440, 1024)),
  ]) {
    testWidgets('entrée, sortie refusée puis perte ($name)', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      Get.reset();
      await ApiClient.instance.startLocalSession(merchantName: 'Test');
      AppDataBinding().dependencies();
      final products = Get.find<ProductsController>().products;
      final stock = Get.find<StockController>();
      products.add(
        const Product(
          id: '11111111-1111-4111-8111-111111111111',
          name: 'Riz local · 5 kg',
          category: 'Vivres',
          purchasePrice: 2800,
          salePrice: 3500,
          quantity: 25,
          alertThreshold: 5,
        ),
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.light,
          initialRoute: AppRoutes.stock,
          getPages: AppPages.pages,
        ),
      );
      await tester.pumpAndSettle();

      Future<void> record(String quantity, {bool exit = false}) async {
        await tester.tap(find.text('Nouveau mouvement').last);
        await tester.pumpAndSettle();
        if (exit) await tester.tap(find.text('Sortie'));
        await tester.enterText(find.byType(TextFormField).first, quantity);
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        final button = find.text('Enregistrer le mouvement');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await record('20');
      expect(
        find.text('Stock actuel : 25 → Nouveau stock : 45'),
        findsOneWidget,
      );
      await save();
      expect(products.single.quantity, 45);
      expect(find.text('+20 unités'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await record('46', exit: true);
      await save();
      expect(find.text('Le stock disponible est de 45'), findsOneWidget);
      expect(products.single.quantity, 45);

      await tester.enterText(find.byType(TextFormField).first, '1');
      await save();
      expect(products.single.quantity, 44);
      expect(stock.movements.first.type, StockMovementType.loss);
      expect(stock.movements.first.note, 'Produit endommagé');

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await Get.delete<OfflineSyncService>(force: true);
      Get.reset();
    });
  }
}
