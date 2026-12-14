import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/core/navigation/app_navigation.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';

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
            page: () => const AppShell(
              title: 'Accueil',
              child: SizedBox.shrink(),
            ),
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

  testWidgets('les écrans secondaires masquent la barre mobile', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage<void>(
            name: AppRoutes.home,
            page: () => const AppShell(
              title: 'Accueil',
              child: SizedBox.shrink(),
            ),
          ),
          GetPage<void>(
            name: AppRoutes.products,
            page: () => const AppShell(
              title: 'Produits',
              child: SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(AppRoutes.products);
    await tester.pumpAndSettle();

    expect(find.text('Produits'), findsOneWidget);
    expect(find.text('Caisse'), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
  });
}
