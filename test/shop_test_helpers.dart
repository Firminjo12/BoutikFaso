import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/modules/shop/controllers/shop_controller.dart';

/// Image PNG de 1 × 1 pixel, en guise de photo de CNIB.
final testPhoto = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==',
  ),
);

/// Attend une opération qui passe par le stockage simulé.
Future<T> settle<T>(WidgetTester tester, Future<T> operation) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  return operation;
}

/// Remplit le dossier sans passer par le sélecteur de photos.
Future<void> fillShopApplication(WidgetTester tester, String name) async {
  final shop = Get.find<ShopController>();
  await settle(
    tester,
    shop.saveShopInfo(
      name: name,
      activity: 'Boutique de quartier',
      phone: '70 12 34 56',
      city: 'Ouagadougou',
      district: 'Gounghin',
      landmark: '',
      storefront: null,
    ),
  );
  await settle(
    tester,
    shop.saveIdentity(
      number: 'B12345678',
      fullName: 'Issa Ouédraogo',
      recto: testPhoto,
      verso: testPhoto,
    ),
  );
}

/// Crée la boutique d’un compte tout neuf puis simule sa validation.
Future<void> openValidatedShop(WidgetTester tester, String name) async {
  final shop = Get.find<ShopController>();
  await fillShopApplication(tester, name);
  expect(await settle(tester, shop.submit()), isNull);
  await tester.pumpAndSettle();
  await settle(tester, shop.simulateValidation());
  await tester.pumpAndSettle();
  Get.offAllNamed<void>(AppRoutes.home);
  await tester.pumpAndSettle();
}
