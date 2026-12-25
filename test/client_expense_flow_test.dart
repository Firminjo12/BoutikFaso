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
import 'package:boutik_faso/core/widgets/mockup_widgets.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/expenses/controllers/expenses_controller.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  for (final (name, size) in [
    ('mobile', const Size(393, 852)),
    ('ordinateur', const Size(1440, 1024)),
  ]) {
    Future<void> open(WidgetTester tester, String route) async {
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      Get.reset();
      await ApiClient.instance.startLocalSession(merchantName: 'Test');
      AppDataBinding().dependencies();
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.light,
          initialRoute: route,
          getPages: AppPages.pages,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String label) async {
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    /// Laisse la barre de confirmation se fermer.
    Future<void> settle(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await Get.delete<OfflineSyncService>(force: true);
      Get.reset();
    }

    testWidgets('ajout d’un client et redémarrage ($name)', (tester) async {
      await open(tester, AppRoutes.clients);
      final controller = Get.find<ClientsController>();

      // Abandonner la saisie n’affiche aucune erreur.
      await tap(tester, 'Ajouter un client');
      if (name == 'ordinateur') {
        await tap(tester, 'Annuler');
      } else {
        Get.back<void>();
        await tester.pumpAndSettle();
      }
      expect(Get.isSnackbarOpen, isFalse);
      expect(controller.clients, isEmpty);

      await tap(tester, 'Ajouter un client');
      await tap(tester, 'Enregistrer le client');
      expect(find.text('Saisissez le nom du client.'), findsOneWidget);
      Finder field(String hint) => find.ancestor(
        of: find.text(hint),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field('Fatou Kaboré'), 'Awa Traoré');
      await tester.enterText(field('+226 70 88 19 02'), '+226 70 88 19 02');
      await tester.enterText(field('Gounghin'), 'Gounghin');
      await tester.enterText(field('Cliente régulière'), 'Paie le vendredi');
      await tap(tester, 'Enregistrer le client');
      await settle(tester);
      expect(find.text('Awa Traoré'), findsOneWidget);

      // Même numéro sans indicatif : refusé.
      expect(controller.phoneInUse('70881902'), isTrue);

      controller.updateClient(
        id: controller.clients.single.id,
        name: 'Awa Sanou',
        phone: '70 88 19 02',
        address: 'Gounghin',
        notes: 'Paie le samedi',
      );
      await settle(tester);
      controller.clients.clear();
      Get.find<OfflineSyncService>().appliedInMemory.clear();
      await Get.find<RemoteDataController>().loadFromServer();
      await tester.pumpAndSettle();
      final client = controller.clients.single;
      expect(client.name, 'Awa Sanou');
      expect(client.notes, 'Paie le samedi');
      await close(tester);
    });

    testWidgets('ajout d’une dépense et redémarrage ($name)', (tester) async {
      await open(tester, AppRoutes.expenses);
      final controller = Get.find<ExpensesController>();
      await tap(tester, 'Ajouter une dépense');
      await tap(tester, 'Enregistrer la dépense');
      expect(find.text('Saisissez un libellé.'), findsOneWidget);
      expect(find.text('Choisissez une catégorie.'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Taxi moto');
      await tester.enterText(
        find.descendant(
          of: find.byType(AmountField),
          matching: find.byType(EditableText),
        ),
        '2000',
      );
      await tap(tester, 'Choisir une catégorie');
      await tap(tester, 'Transport');
      await tap(tester, 'Enregistrer la dépense');
      await settle(tester);

      final saved = controller.expenses.single;
      expect((saved.category, saved.amount), ('Transport', 2000));
      expect(controller.todayTotal, 2000);
      expect(controller.weekTotal, 2000);
      expect(controller.monthTotal, 2000);

      controller.expenses.clear();
      Get.find<OfflineSyncService>().appliedInMemory.clear();
      await Get.find<RemoteDataController>().loadFromServer();
      await tester.pumpAndSettle();
      expect(controller.expenses.single.date, saved.date);
      expect(controller.expenses.single.date.isUtc, isFalse);

      if (name == 'mobile') await tap(tester, 'Transport');
      await tap(tester, 'Supprimer');
      await tap(tester, 'Supprimer');
      expect(controller.expenses, isEmpty);
      await close(tester);
    });
  }
}
