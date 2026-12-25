import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/core/utils/formatters.dart';
import 'package:boutik_faso/modules/expenses/controllers/expenses_controller.dart';
import 'package:boutik_faso/modules/expenses/models/expense.dart';
import 'package:boutik_faso/modules/home/bindings/home_binding.dart';
import 'package:boutik_faso/modules/home/models/activity_report.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';

Sale _sale(
  String number,
  DateTime date,
  int quantity, {
  PaymentMethod method = PaymentMethod.cash,
  int discount = 0,
}) => Sale(
  receiptNumber: number,
  date: date,
  paymentMethod: method,
  lines: [
    SaleLine(
      productId: 'riz',
      productName: 'Riz',
      quantity: quantity,
      unitPrice: 1000,
      purchasePrice: 700,
    ),
  ],
  total: quantity * 1000 - discount,
  discount: discount,
);

Expense _expense(String category, int amount, DateTime date) => Expense(
  id: '$category$amount',
  description: category,
  category: category,
  amount: amount,
  date: date,
);

void main() {
  group('ActivityReport', () {
    final now = DateTime(2026, 11, 21, 15);
    final sales = [
      _sale('1', DateTime(2026, 11, 21, 23, 59), 10, discount: 500),
      _sale('2', DateTime(2026, 11, 15), 5, method: PaymentMethod.orangeMoney),
      _sale('3', DateTime(2026, 11, 18), 4, method: PaymentMethod.credit),
      // Juste avant la période : compte seulement pour l’évolution.
      _sale('4', DateTime(2026, 11, 14, 23, 59), 10),
      _sale('5', DateTime(2026, 6, 1), 3),
      _sale('6', DateTime(2026, 5, 31, 23), 50),
    ];
    final report = ActivityReport(
      sales: sales,
      expenses: [
        _expense('Transport', 1000, DateTime(2026, 11, 16)),
        _expense('Loyer', 2000, DateTime(2026, 11, 15)),
        _expense('Approvisionnement', 9000, DateTime(2026, 11, 20)),
        _expense('Transport', 800, DateTime(2026, 11, 14)),
      ],
      days: 7,
      now: now,
    );

    test('bénéfice sans compter deux fois les achats de stock', () {
      expect(report.revenue, 18500);
      expect(report.cost, 13300);
      expect(report.grossMargin, 5200);
      expect(report.runningCosts, 3000);
      expect(report.profit, 2200);
      expect(report.costsByCategory.first, (label: 'Loyer', value: 2000));
      expect(report.averageBasket, 6167);
    });

    test('évolution, paiements encaissés et jours', () {
      expect(report.growth, 85);
      expect(report.paidTotal, 14500);
      expect(report.paidByMethod[PaymentMethod.orangeMoney], 5000);
      expect(report.datedPoints.first, (label: 'Dim. 15', value: 5000));
      expect(report.datedPoints.last, (label: 'Sam. 21', value: 9500));
      expect(report.rangeLabel, '15–21 novembre');
    });

    test('six mois glissants, même à cheval sur deux années', () {
      expect(report.monthly.first, (month: DateTime(2026, 6), value: 3000));
      expect(report.monthly.last.value, 28500);
      final january = ActivityReport(
        sales: sales,
        expenses: const [],
        days: 30,
        now: DateTime(2027, 1, 5),
      );
      expect(january.monthly.first.month, DateTime(2026, 8));
      expect(january.growth, -100);
      expect(january.points, hasLength(30));
    });

    test('une journée est découpée par tranches de trois heures', () {
      final today = ActivityReport(
        sales: sales,
        expenses: const [],
        days: 1,
        now: now,
      );
      expect(today.points, hasLength(8));
      expect(today.points.last, (label: '21 h', value: 9500));
      expect(today.growth, isNull);
    });

    test('formats', () {
      expect(formatThousands(75000), '75');
      expect(formatThousands(500), '0,5');
      expect(formatThousands(2000), '2');
      expect(formatDecimal(26.66, 1), '26,7');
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
      ('petit ordinateur', const Size(960, 800)),
    ]) {
      testWidgets('accueil puis rapports ($name)', (tester) async {
        final desktop = name != 'mobile';
        FlutterSecureStorage.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        Get.reset();
        await ApiClient.instance.startLocalSession(merchantName: 'Test');
        HomeBinding().dependencies();
        await tester.pumpWidget(
          GetMaterialApp(
            theme: AppTheme.light,
            initialRoute: AppRoutes.home,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();
        // Une boutique vide s’affiche aussi.
        expect(find.text('0 FCFA'), findsWidgets);

        final now = DateTime.now();
        Get.find<SalesController>().sales.assignAll([
          _sale('BF-0002', now, 3),
          _sale('BF-0001', DateTime(now.year, now.month, now.day - 20), 8),
        ]);
        Get.find<ExpensesController>().expenses.assignAll([
          _expense('Transport', 400, now),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('3 000 FCFA'), findsWidgets);
        final reference = find.text(desktop ? '#BF-0002' : 'Vente #BF-0002');
        // Les cartes du bas ne sont construites qu’au défilement.
        if (reference.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            reference,
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).last,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await tester.ensureVisible(reference);
        await tester.pumpAndSettle();
        await tester.tap(reference);
        await tester.pumpAndSettle();
        expect(Get.currentRoute, AppRoutes.saleReceipt);

        Get.toNamed<void>(AppRoutes.reports);
        await tester.pumpAndSettle();
        expect(find.text('500 FCFA'), findsOneWidget);
        if (desktop) {
          await tester.tap(find.byType(MenuAnchor));
          await tester.pumpAndSettle();
          await tester.tap(find.text('30 derniers jours'));
        } else {
          await tester.tap(find.text('30 jours'));
        }
        await tester.pumpAndSettle();
        expect(find.text('11 000 FCFA'), findsWidgets);
        expect(find.text('2 900 FCFA'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await Get.delete<OfflineSyncService>(force: true);
        Get.reset();
      });
    }
  });
}
