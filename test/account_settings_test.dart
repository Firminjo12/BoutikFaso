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

import 'shop_test_helpers.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  testWidgets('boutique et compte modifiables, reconnexion', (tester) async {
    OfflineAccounts.computeInline = true;
    addTearDown(() => OfflineAccounts.computeInline = false);
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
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

    Future<void> tap(String label) async {
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> fill(List<String> values) async {
      final fields = find.byType(TextFormField);
      for (var i = 0; i < values.length; i++) {
        await tester.enterText(fields.at(i), values[i]);
      }
      await tester.pumpAndSettle();
    }

    Future<void> logout() async {
      final done = auth.logout();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await done;
      await tester.pumpAndSettle();
    }

    await tap('Créer un compte');
    await fill(['Issa Ouédraogo', '70 12 34 56', 'Boutique2026!']);
    await tap('Créer mon compte');
    expect(Get.currentRoute, AppRoutes.home);
    expect(find.text('Créer ma boutique'), findsOneWidget);
    await openValidatedShop(tester, 'Wend Panga');

    // Le même téléphone ne peut pas créer un deuxième compte.
    await logout();
    await tap('Créer un compte');
    await fill(['Autre', '+226 70 12 34 56', 'Autre2026!']);
    await tap('Créer mon compte');
    expect(find.textContaining('Un compte existe déjà'), findsOneWidget);
    await tap('J’ai déjà un compte');
    await fill(['70123456', 'Boutique2026!']);
    await tap('Se connecter');
    expect(Get.currentRoute, AppRoutes.home);

    final remote = Get.find<RemoteDataController>();
    Get.toNamed<void>(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('Issa Ouédraogo · Administrateur'), findsOneWidget);

    await tap('Ma boutique');
    expect(Get.currentRoute, AppRoutes.myShop);
    expect(find.text('Validée'), findsOneWidget);
    expect(find.text('Identité : CNIB vérifiée'), findsOneWidget);
    await tap('Modifier les informations');
    await fill(['Boutique Wend Panga', 'Ouagadougou, Burkina Faso']);
    await tap('Enregistrer');
    expect(find.text('Boutique Wend Panga'), findsOneWidget);
    expect(find.text('Ouagadougou, Burkina Faso'), findsOneWidget);
    // Nom changé : revérifié, mais les ventes restent ouvertes.
    expect(find.text('En cours de vérification'), findsOneWidget);
    expect(find.text('Modifications en cours de vérification'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    // Mauvais mot de passe actuel : rien ne change.
    await tap('Mon compte');
    await fill(['Issa Ouédraogo', '70 99 88 77', 'faux-mot', 'Nouveau2026!']);
    await tap('Enregistrer');
    expect(find.text('Le mot de passe actuel est incorrect.'), findsOneWidget);
    await fill(['Issa O.', '70 99 88 77', 'Boutique2026!', 'Nouveau2026!']);
    await tap('Enregistrer');
    expect(remote.activeUserName.value, 'Issa O.');
    expect(remote.activeUserPhone.value, '70 99 88 77');

    // Les modifications survivent à la déconnexion.
    await logout();
    await fill(['70123456', 'Boutique2026!']);
    await tap('Se connecter');
    expect(Get.currentRoute, AppRoutes.auth);
    await fill(['70998877', 'Boutique2026!']);
    await tap('Se connecter');
    expect(Get.currentRoute, AppRoutes.auth);
    await fill(['70998877', 'Nouveau2026!']);
    await tap('Se connecter');
    expect(Get.currentRoute, AppRoutes.home);
    await tester.pumpAndSettle();
    expect(remote.activeMerchantName.value, 'Boutique Wend Panga');
    expect(remote.activeMerchantAddress.value, 'Ouagadougou, Burkina Faso');
    expect(remote.activeUserName.value, 'Issa O.');
    expect(await ApiClient.instance.localMerchantName, 'Boutique Wend Panga');

    await tester.pumpWidget(const SizedBox());
    await Get.delete<OfflineSyncService>(force: true);
    Get.reset();
  });
}
