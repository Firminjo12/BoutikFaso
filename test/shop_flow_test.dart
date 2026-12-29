import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/offline_accounts.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/auth/controllers/auth_controller.dart';
import 'package:boutik_faso/modules/shop/controllers/shop_controller.dart';
import 'package:boutik_faso/modules/shop/models/shop_application.dart';

import 'shop_test_helpers.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  Future<AuthController> start(WidgetTester tester, Size size) async {
    OfflineAccounts.computeInline = true;
    addTearDown(() => OfflineAccounts.computeInline = false);
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    Get.reset();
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
    return auth;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> register(WidgetTester tester) async {
    await tap(tester, 'Inscrivez-vous');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Issa Ouédraogo');
    await tester.enterText(fields.at(1), '70 12 34 56');
    await tester.enterText(fields.at(2), 'Boutique2026!');
    await tester.pumpAndSettle();
    await tap(tester, 'Créer mon compte');
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await Get.delete<OfflineSyncService>(force: true);
    Get.reset();
  }

  /// Onglets de la barre du bas.
  Finder tab(String label) => find.descendant(
    of: find.byType(BottomAppBar).evaluate().isEmpty
        ? find.byType(Scaffold).first
        : find.byType(BottomAppBar),
    matching: find.text(label),
  );

  testWidgets('mobile : créer la boutique, attendre, corriger, ouvrir', (
    tester,
  ) async {
    final auth = await start(tester, const Size(393, 852));
    await register(tester);
    final shop = Get.find<ShopController>();
    final sync = Get.find<OfflineSyncService>();

    // Sans boutique : pas de barre de navigation, un seul bouton.
    expect(Get.currentRoute, AppRoutes.home);
    expect(shop.status.value, ShopStatus.none);
    expect(find.text('Vous n’avez pas encore de boutique'), findsOneWidget);
    expect(tab('Caisse'), findsNothing);
    expect(tab('Stock'), findsNothing);
    for (final route in [AppRoutes.sales, AppRoutes.products]) {
      Get.toNamed<void>(route);
      await tester.pumpAndSettle();
      expect(Get.currentRoute, AppRoutes.home, reason: route);
    }

    // Étape 1 : les erreurs sont listées.
    await tap(tester, 'Créer ma boutique');
    expect(Get.currentRoute, AppRoutes.shopInfo);
    expect(find.text('Étape 1 sur 3'), findsOneWidget);
    await tap(tester, 'Continuer');
    expect(find.text('4 informations à corriger'), findsOneWidget);
    expect(find.text('Saisissez le nom de votre boutique.'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(find.text('Saisissez votre type d’activité.'), findsOneWidget);
    await tester.enterText(fields.at(0), 'Boutique Wend Panga');
    // Un exemple proposé se choisit au toucher.
    await tester.enterText(fields.at(1), 'rest');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Restaurant'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Restaurant'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    // Mais le commerçant peut écrire autre chose.
    await tester.enterText(fields.at(1), ' Vente  de volailles ');
    await tester.enterText(fields.at(2), '70 12');
    await tester.enterText(fields.at(3), 'Ouagadougou');
    await tester.enterText(fields.at(4), 'Gounghin');
    await tester.pumpAndSettle();
    await tap(tester, 'Continuer');
    expect(find.text('1 information à corriger'), findsOneWidget);
    expect(
      find.text('Numéro incomplet : 8 chiffres attendus.'),
      findsOneWidget,
    );
    await tester.enterText(fields.at(2), '70 12 34 56');
    await tap(tester, 'Continuer');

    // Étape 2 : « Continuer » attend le numéro et les deux photos.
    expect(Get.currentRoute, AppRoutes.shopIdentity);
    expect(find.text('Vérifions votre identité'), findsOneWidget);
    expect(find.text('Issa Ouédraogo'), findsOneWidget);
    final next = find.widgetWithText(FilledButton, 'Continuer');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    expect(find.text('Ajouter la photo'), findsNWidgets(2));
    await settle(
      tester,
      shop.saveIdentity(
        number: 'b 1234 5678',
        fullName: 'Issa Ouédraogo',
        recto: testPhoto,
        verso: testPhoto,
      ),
    );
    Get.toNamed<void>(AppRoutes.shopReview);
    await tester.pumpAndSettle();

    // Étape 3 : récapitulatif ; envoi bloqué sans attestation ni Internet.
    expect(find.text('Vérifiez avant d’envoyer'), findsOneWidget);
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
    expect(find.text('Vente de volailles'), findsOneWidget);
    expect(find.text('Gounghin, Ouagadougou'), findsOneWidget);
    expect(find.text('B12345678'), findsOneWidget);
    final send = find.widgetWithText(FilledButton, 'Envoyer pour vérification');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tap(tester, 'J’atteste que ces informations sont exactes.');
    expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
    sync.offline.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Connexion requise'), findsOneWidget);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    sync.offline.value = false;
    await tester.pumpAndSettle();
    await tap(tester, 'Envoyer pour vérification');

    // Dossier envoyé : catalogue ouvert, ventes fermées.
    expect(Get.currentRoute, AppRoutes.shopSubmitted);
    expect(shop.status.value, ShopStatus.pending);
    expect(shop.application.value.recto, isNull);
    expect(
      find.textContaining('Notre équipe vérifie Boutique Wend Panga'),
      findsOneWidget,
    );
    expect(tab('Stock'), findsOneWidget);
    expect(tab('Caisse'), findsNothing);
    expect(tab('Dettes'), findsNothing);
    await tap(tester, 'Retour à l’accueil');
    expect(find.text('Votre dossier est en cours d’examen'), findsOneWidget);
    Get.toNamed<void>(AppRoutes.products);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.products);
    Get.offAllNamed<void>(AppRoutes.sales);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.home);

    // L’état survit à la déconnexion.
    final done = auth.logout();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await done;
    await tester.pumpAndSettle();
    final login = find.byType(TextFormField);
    await tester.enterText(login.at(0), '70123456');
    await tester.enterText(login.at(1), 'Boutique2026!');
    await tap(tester, 'Se connecter');
    expect(shop.status.value, ShopStatus.pending);
    expect(find.text('Votre dossier est en cours d’examen'), findsOneWidget);

    // Refus : motif, notification, correction.
    await tap(tester, 'Simuler un refus');
    expect(find.text('Votre dossier doit être corrigé'), findsOneWidget);
    expect(
      find.textContaining('verso de la CNIB est illisible'),
      findsOneWidget,
    );
    Get.toNamed<void>(AppRoutes.notifications);
    await tester.pumpAndSettle();
    expect(find.text('Dossier refusé'), findsOneWidget);
    await tap(tester, 'Corriger');
    expect(Get.currentRoute, AppRoutes.shopIdentity);
    // Les photos envoyées ne sont plus sur l’appareil : à reprendre.
    expect(find.text('Ajouter la photo'), findsNWidgets(2));
    await fillShopApplication(tester, 'Boutique Wend Panga');
    expect(await settle(tester, shop.submit()), isNull);
    await tester.pumpAndSettle();
    expect(shop.status.value, ShopStatus.pending);

    // Validation : tout s’ouvre.
    Get.offAllNamed<void>(AppRoutes.home);
    await tester.pumpAndSettle();
    await tap(tester, 'Simuler la validation');
    expect(Get.currentRoute, AppRoutes.shopValidated);
    expect(find.text('Votre boutique est validée !'), findsOneWidget);
    expect(tab('Caisse'), findsOneWidget);
    expect(tab('Dettes'), findsOneWidget);
    await tap(tester, 'Faire ma première vente');
    expect(Get.currentRoute, AppRoutes.sales);
    await finish(tester);
  });

  testWidgets('ordinateur : menu réduit sans boutique et en vérification', (
    tester,
  ) async {
    await start(tester, const Size(1440, 1024));
    await register(tester);
    expect(find.text('Aucune boutique'), findsOneWidget);
    expect(find.text('Tableau de bord'), findsOneWidget);
    expect(find.text('Paramètres'), findsOneWidget);
    expect(find.text('Caisse'), findsNothing);
    expect(find.text('Produits'), findsNothing);

    final shop = Get.find<ShopController>();
    await fillShopApplication(tester, 'Boutique Wend Panga');
    expect(await settle(tester, shop.submit()), isNull);
    Get.offAllNamed<void>(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(find.text('Boutique en vérification'), findsOneWidget);
    expect(find.text('En vérification'), findsOneWidget);
    expect(find.text('Produits'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('Caisse'), findsNothing);
    expect(find.text('Dettes'), findsNothing);
    await finish(tester);
  });
}
