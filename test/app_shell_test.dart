import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/core/navigation/app_navigation.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/modules/shop/shop_access.dart';

void main() {
  setUp(() {
    Get.reset();
    Get.put<RemoteDataController>(RemoteDataController(), permanent: true);
  });

  tearDown(Get.reset);

  testWidgets('la barre mobile suit la maquette', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage<void>(
            name: AppRoutes.home,
            page: () =>
                const AppShell(title: 'Accueil', child: SizedBox.shrink()),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Accueil'), findsWidgets);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('Caisse'), findsOneWidget);
    expect(find.text('Dettes'), findsOneWidget);
    expect(find.text('Menu'), findsOneWidget);
  });

  testWidgets('la barre ne montre que les écrans du rôle', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage<void>(
            name: AppRoutes.home,
            page: () =>
                const AppShell(title: 'Accueil', child: SizedBox.shrink()),
          ),
          GetPage<void>(
            name: AppRoutes.stock,
            page: () => const Text('écran stock'),
            middlewares: [ShopAccess(ShopAccessLevel.catalogue)],
          ),
        ],
      ),
    );
    final role = Get.find<RemoteDataController>().activeRole;
    for (final (value, shown, hidden) in [
      ('cashier', ['Caisse', 'Dettes', 'Menu'], ['Stock']),
      ('stock_manager', ['Stock', 'Menu'], ['Caisse', 'Dettes']),
      ('manager', ['Stock', 'Caisse', 'Dettes', 'Menu'], <String>[]),
    ]) {
      role.value = value;
      Get.offAllNamed<void>(AppRoutes.home);
      await tester.pumpAndSettle();
      for (final label in shown) {
        expect(find.text(label), findsOneWidget, reason: '$value : $label');
      }
      for (final label in hidden) {
        expect(find.text(label), findsNothing, reason: '$value : $label');
      }
    }
    role.value = 'cashier';
    Get.toNamed<void>(AppRoutes.stock);
    await tester.pumpAndSettle();
    expect(find.text('écran stock'), findsNothing);
    expect(ShopAccess.roleOpens(AppRoutes.products, 'cashier'), isTrue);
    expect(ShopAccess.roleOpens(AppRoutes.shopInfo, 'manager'), isFalse);
    expect(ShopAccess.roleOpens(AppRoutes.shopInfo, 'owner'), isTrue);
  });

  testWidgets('les écrans secondaires gardent la barre mobile', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage<void>(
            name: AppRoutes.home,
            page: () =>
                const AppShell(title: 'Accueil', child: SizedBox.shrink()),
          ),
          GetPage<void>(
            name: AppRoutes.products,
            page: () =>
                const AppShell(title: 'Produits', child: SizedBox.shrink()),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(AppRoutes.products);
    await tester.pumpAndSettle();

    expect(find.text('Produits'), findsOneWidget);
    expect(find.text('Caisse'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
  });
}
