import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_accounts.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/auth/controllers/auth_controller.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';

import 'shop_test_helpers.dart';

const _rice = Product(
  id: '11111111-1111-4111-8111-111111111111',
  name: 'Riz local · 5 kg',
  category: 'Alimentation',
  purchasePrice: 2800,
  salePrice: 3500,
  quantity: 25,
  alertThreshold: 5,
);

OfflineSyncService get _sync => Get.find();
SalesController get _sales => Get.find();

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester, Size size) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  Get.reset();
  await ApiClient.instance.startLocalSession(merchantName: 'Boutique Test');
  AppDataBinding().dependencies();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: AppTheme.light,
      initialRoute: AppRoutes.menu,
      getPages: AppPages.pages,
    ),
  );
  await tester.pumpAndSettle();
  _sync.offline.value = true;
  Get.offAllNamed<void>(AppRoutes.home);
  await tester.pumpAndSettle();
  Get.find<ProductsController>().products.assignAll(const [_rice]);
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await Get.delete<OfflineSyncService>(force: true);
  Get.reset();
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  testWidgets('mobile : vente hors ligne, erreur, envoi puis redémarrage', (
    tester,
  ) async {
    await _start(tester, const Size(393, 852));
    expect(find.text('Accueil · Hors ligne'), findsOneWidget);
    expect(
      find.text('0 opération en attente · Vous pouvez continuer.'),
      findsOneWidget,
    );

    await _tap(tester, 'Nouvelle vente hors ligne');
    expect(find.text('Caisse · Hors ligne'), findsOneWidget);
    await _tap(tester, _rice.name);
    await _tap(tester, 'Voir le panier · 3 500 FCFA');
    await _tap(tester, 'Valider la vente hors ligne');
    expect(find.text('Orange Money · indisponible'), findsOneWidget);
    expect(find.text('Moov Money · indisponible'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '5000');
    await tester.pumpAndSettle();
    expect(find.text('Monnaie à rendre : 1 500 FCFA'), findsOneWidget);
    await _tap(tester, 'Enregistrer sur cet appareil');
    expect(find.text('1 opération en attente'), findsOneWidget);
    expect(_sales.sales.single.pending, isTrue);

    await _tap(tester, 'Voir les opérations en attente');
    expect(find.text('Vente #BF-0001'), findsOneWidget);
    expect(find.text('3 500 FCFA'), findsOneWidget);

    // Erreur réseau : rien n’est perdu.
    await _tap(tester, 'Retour Internet · Synchroniser');
    expect(find.text('Envoi en cours…'), findsOneWidget);
    await _tap(tester, 'Simuler une erreur réseau');
    await tester.pump(OfflineSyncService.demoDuration);
    expect(find.text('Réessayons ensemble.'), findsOneWidget);
    expect(_sync.pendingCount.value, 1);

    await _tap(tester, 'Réessayer');
    await tester.pump(OfflineSyncService.demoDuration);
    await tester.pumpAndSettle();
    expect(find.text('Tout est à jour.'), findsOneWidget);
    expect(find.text('0 opération en attente'), findsOneWidget);
    expect(find.text('1 opération confirmée par le serveur.'), findsOneWidget);
    expect(find.text('Confirmée par le serveur'), findsOneWidget);
    expect(_sync.offline.value, isFalse);
    expect(_sales.sales.single.pending, isFalse);
    await _tap(tester, 'Retour à l’accueil');
    expect(find.text('Accueil · Hors ligne'), findsNothing);

    // Après une fermeture, la vente confirmée est toujours là.
    await _finish(tester);
    AppDataBinding().dependencies();
    await _sync.restorePendingOperations();
    Get.find<ProductsController>().products.assignAll(const [_rice]);
    await Get.find<RemoteDataController>().loadFromServer();
    expect(_sales.sales.single.receiptNumber, 'BF-0001');
    expect(_sales.sales.single.pending, isFalse);
    expect(Get.find<ProductsController>().products.single.quantity, 24);
    expect(_sync.pendingCount.value, 0);
    expect(_sync.lastSyncAt.value, isNotNull);
    await _finish(tester);
  });

  testWidgets('connexion hors ligne : mot de passe vérifié', (tester) async {
    OfflineAccounts.computeInline = true;
    addTearDown(() => OfflineAccounts.computeInline = false);
    Future<void> press(String label, bool Function() done) async {
      await _tap(tester, label);
      expect(done(), isTrue, reason: label);
    }

    Future<void> fill(String phone, String password) async {
      await tester.enterText(find.byType(TextFormField).at(0), phone);
      await tester.enterText(find.byType(TextFormField).at(1), password);
      await tester.pumpAndSettle();
    }

    FlutterSecureStorage.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    Get.reset();
    // Service déjà présent, comme après une déconnexion.
    Get.put(OfflineSyncService(), permanent: true);
    final auth = Get.put(AuthController(), permanent: true);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        initialRoute: AppRoutes.auth,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();

    // Avec Internet, pas d’accès hors ligne ; il apparaît sans réseau.
    const offlineAccess = 'Voir l’état hors ligne';
    expect(find.text(offlineAccess), findsNothing);
    _sync.offline.value = true;
    await tester.pumpAndSettle();
    expect(find.text(offlineAccess), findsOneWidget);
    _sync.offline.value = false;
    await tester.pumpAndSettle();
    expect(find.text(offlineAccess), findsNothing);

    // Appareil neuf : aucun compte activé.
    Get.toNamed<void>(AppRoutes.offlineLogin);
    await tester.pumpAndSettle();
    await fill('70 12 34 56', 'Boutique2026!');
    const open = 'Ouvrir ma boutique hors ligne';
    await press(open, () => auth.offlineError.value.isNotEmpty);
    expect(find.textContaining('Aucun compte n’est activé'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    // Un compte jamais créé ne peut pas se connecter.
    await fill('+226 70 12 34 56', 'Boutique2026!');
    await press('Se connecter', () => auth.errorMessage.value.isNotEmpty);
    expect(Get.currentRoute, AppRoutes.auth);

    Future<void> register(String name, String phone, String shop) async {
      await _tap(tester, 'Créer un compte');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), name);
      await tester.enterText(fields.at(1), phone);
      await tester.enterText(fields.at(2), 'Boutique2026!');
      await tester.pumpAndSettle();
      await press('Créer mon compte', () => Get.currentRoute == AppRoutes.home);
      expect(find.text('Créer ma boutique'), findsOneWidget);
      await openValidatedShop(tester, shop);
    }

    Future<void> logout() async {
      // L’appel au serveur attend des minuteries : faire avancer le temps.
      final done = auth.logout();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await done;
      await tester.pumpAndSettle();
    }

    await register('Issa Ouédraogo', '+226 70 12 34 56', 'Wend Panga');
    final remote = Get.find<RemoteDataController>();
    expect(remote.activeMerchantName.value, 'Wend Panga');
    expect(remote.activeUserName.value, 'Issa Ouédraogo');
    expect(_sync.offline.value, isFalse);
    Get.find<ProductsController>().saveProduct(_rice);
    await tester.pumpAndSettle();
    final stored = await ApiClient.instance.storage.readAll();
    expect(stored.values.join(), isNot(contains('Boutique2026!')));

    // La déconnexion vide l’écran, pas l’appareil.
    await logout();
    expect(Get.find<ProductsController>().products, isEmpty);

    // Un deuxième compte a sa propre boutique, vide.
    await register('Awa Traoré', '70 00 00 01', 'Chez Awa');
    expect(Get.find<ProductsController>().products, isEmpty);
    expect(remote.activeMerchantName.value, 'Chez Awa');
    await logout();
    expect(find.text('Se connecter'), findsOneWidget);

    // Mauvais mot de passe : refusé, même sans serveur.
    await fill('70123456', 'mauvais-mot');
    await press('Se connecter', () => auth.errorMessage.value.isNotEmpty);
    expect(Get.currentRoute, AppRoutes.auth);
    await fill('70123456', 'Boutique2026!');
    await press('Se connecter', () => Get.currentRoute == AppRoutes.home);
    expect(Get.find<ProductsController>().products.single.name, _rice.name);
    await logout();

    Get.toNamed<void>(AppRoutes.offlineLogin);
    await tester.pumpAndSettle();
    await fill('70123456', 'mauvais-mot');
    await press(open, () => auth.offlineError.value.isNotEmpty);
    expect(find.text('Connexion impossible'), findsOneWidget);
    expect(await ApiClient.instance.accessToken, isNull);

    await fill('70123456', 'Boutique2026!');
    await press(open, () => Get.currentRoute == AppRoutes.home);
    expect(find.text('Accueil · Hors ligne'), findsOneWidget);
    expect(Get.find<ProductsController>().products.single.name, _rice.name);
    await _finish(tester);
  });

  test('condensat conforme au vecteur PBKDF2-HMAC-SHA256', () {
    expect(
      base64Decode(
        derivePasswordHash('password', base64Encode(utf8.encode('salt')), 4096),
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
      'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
    );
  });

  testWidgets('mobile : vente à crédit hors ligne', (tester) async {
    await _start(tester, const Size(393, 852));
    final clients = Get.find<ClientsController>();
    clients.addClient(name: 'Fatou Kaboré', phone: '70881952');
    await tester.pumpAndSettle();
    await _tap(tester, 'Nouvelle vente hors ligne');
    await _tap(tester, _rice.name);
    await _tap(tester, 'Voir le panier · 3 500 FCFA');
    await _tap(tester, 'Valider la vente hors ligne');
    await _tap(tester, 'Vente à crédit');
    await _tap(tester, 'Choisir');
    await _tap(tester, 'Confirmer le crédit');
    expect(_sales.sales.single.paymentMethod, PaymentMethod.credit);
    expect(_sales.sales.single.pending, isTrue);
    expect(clients.clients.single.outstandingBalance, 3500);
    expect(find.text('Dette créée'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('ordinateur : Mobile Money bloqué hors ligne', (tester) async {
    await _start(tester, const Size(1440, 1024));
    expect(find.text('Hors ligne'), findsOneWidget);
    Get.toNamed<void>(AppRoutes.sales);
    await tester.pumpAndSettle();
    expect(find.text('Orange Money · indisponible'), findsOneWidget);
    _sync.offline.value = false;
    await tester.pumpAndSettle();
    await _tap(tester, 'Orange Money');
    expect(find.text('Reçu (FCFA)'), findsNothing);
    _sync.offline.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Reçu (FCFA)'), findsOneWidget);
    await _finish(tester);
  });
}
