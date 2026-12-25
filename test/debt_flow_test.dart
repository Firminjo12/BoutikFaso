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
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/clients/models/client.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';

const _id = '22222222-2222-4222-8222-222222222222';
final _now = DateTime.now();
DateTime _day(int offset) =>
    DateTime(_now.year, _now.month, _now.day + offset, 10);

Client _client(int balance) => Client(
  id: _id,
  name: 'Aminata Ouédraogo',
  phone: '+226 70 12 34 56',
  totalPurchases: 25000,
  outstandingBalance: balance,
);

ClientTransaction _credit(int amount, int day, int due) => ClientTransaction(
  id: 'credit$day',
  clientId: _id,
  type: ClientTransactionType.creditSale,
  amount: amount,
  date: _day(day),
  description: 'Vente à crédit',
  dueDate: _day(due),
);

ClientTransaction _repaid(int amount, int day) => ClientTransaction(
  id: 'repaid$day',
  clientId: _id,
  type: ClientTransactionType.repayment,
  amount: amount,
  date: _day(day),
  description: 'Remboursement',
);

void main() {
  group('Debt.fromLedger', () {
    test('un ancien crédit soldé ne met pas le nouveau en retard', () {
      final debt = Debt.fromLedger(_client(3000), [
        _credit(3000, -1, 6),
        _repaid(8000, -20),
        _credit(8000, -40, -33),
      ]);
      expect(debt.status, DebtStatus.unpaid);
      expect((debt.initial, debt.repaid), (3000, 0));
      expect(debt.dueDate, _day(6));
      expect(debt.since, _day(-1));
    });

    test('un remboursement solde d’abord le crédit le plus ancien', () {
      final ledger = [_credit(5000, -20, -13), _credit(4000, -5, 2)];
      expect(Debt.fromLedger(_client(9000), ledger).status, DebtStatus.overdue);
      final debt = Debt.fromLedger(_client(4000), [
        ...ledger,
        _repaid(5000, -1),
      ]);
      expect(debt.status, DebtStatus.partial);
      expect((debt.initial, debt.repaid), (9000, 5000));
      expect(debt.dueDate, _day(2));
    });

    test('une dette entièrement remboursée garde son montant initial', () {
      final debt = Debt.fromLedger(_client(0), [
        _credit(5000, -20, -13),
        _repaid(5000, -1),
      ]);
      expect(debt.status, DebtStatus.settled);
      expect((debt.initial, debt.repaid), (5000, 5000));
    });
  });

  group('écrans', () {
    setUpAll(() async {
      final loader = FontLoader('Inter')
        ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
      await loader.load();
    });

    for (final (name, size) in [
      ('mobile', const Size(393, 852)),
      ('ordinateur', const Size(1440, 1024)),
    ]) {
      testWidgets('remboursement partiel et redémarrage ($name)', (
        tester,
      ) async {
        final desktop = name == 'ordinateur';
        FlutterSecureStorage.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        Get.reset();
        await ApiClient.instance.startLocalSession(merchantName: 'Test');
        AppDataBinding().dependencies();
        final controller = Get.find<ClientsController>();
        void seed() {
          controller.clients.assignAll([_client(15000)]);
          controller.transactions.assignAll([
            _repaid(10000, -6),
            _credit(25000, -11, -3),
          ]);
        }

        seed();
        await tester.pumpWidget(
          GetMaterialApp(
            theme: AppTheme.light,
            initialRoute: AppRoutes.debts,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          final finder = find.text(label).last;
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        final amount = find.byWidgetPredicate(
          (widget) => widget is TextField && widget.decoration?.hintText == '0',
        );
        await tap('Aminata Ouédraogo');
        expect(find.textContaining('Dette initiale : 25 000 FCFA'), findsOne);
        await tap('Enregistrer un remboursement');
        await tester.enterText(amount, '16000');
        await tester.pumpAndSettle();
        expect(find.text('Le solde dû est de 15 000 FCFA.'), findsOne);
        await tap('Enregistrer le remboursement');
        expect(controller.clients.single.outstandingBalance, 15000);

        await tester.enterText(amount, '5000');
        await tester.pumpAndSettle();
        expect(
          find.text(
            desktop
                ? 'Nouveau solde : 10 000 FCFA'
                : '15 000 − 5 000 = 10 000 FCFA',
          ),
          findsOne,
        );
        await tap('Enregistrer le remboursement');
        expect(controller.clients.single.outstandingBalance, 10000);
        expect(find.text('Remboursement enregistré'), findsOne);
        await tap(desktop ? 'Fermer' : 'Voir le carnet actualisé');
        expect(Get.currentRoute, AppRoutes.debts);
        expect(find.text('10 000 FCFA'), findsWidgets);

        // Après une fermeture, le remboursement est relu depuis la file.
        Get.find<OfflineSyncService>().appliedInMemory.clear();
        seed();
        await Get.find<RemoteDataController>().loadFromServer();
        await tester.pumpAndSettle();
        expect(controller.clients.single.outstandingBalance, 10000);
        expect(controller.transactions.first.method, 'Espèces');

        await tester.pumpWidget(const SizedBox());
        await Get.delete<OfflineSyncService>(force: true);
        Get.reset();
      });
    }
  });
}
