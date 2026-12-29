import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/core/routes/app_pages.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/core/theme/app_theme.dart';
import 'package:boutik_faso/modules/home/models/activity_report.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/sales/controllers/sales_controller.dart';
import 'package:boutik_faso/modules/sales/models/sale.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

/// Répond aux annulations ; tout le reste est injoignable.
class _Server extends Interceptor {
  String? refusal;
  final voided = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!options.path.endsWith('/void')) {
      return handler.reject(
        DioException.connectionError(requestOptions: options, reason: 'coupé'),
      );
    }
    voided.add(options.path);
    final refusal = this.refusal;
    final response = Response<Map<String, dynamic>>(
      requestOptions: options,
      statusCode: refusal == null ? 200 : 409,
      data: {'detail': ?refusal},
    );
    if (refusal == null) return handler.resolve(response);
    handler.reject(
      DioException.badResponse(
        statusCode: 409,
        requestOptions: options,
        response: response,
      ),
    );
  }
}

Sale _sale({
  String? id = 'vente-1',
  DateTime? date,
  bool voided = false,
  bool pending = false,
}) => Sale(
  id: id,
  voided: voided,
  pending: pending,
  receiptNumber: 'BF-0001',
  date: date ?? DateTime.now(),
  paymentMethod: PaymentMethod.cash,
  total: 1000,
  lines: const [
    SaleLine(
      productId: 'riz',
      productName: 'Riz',
      quantity: 2,
      unitPrice: 500,
      purchasePrice: 400,
    ),
  ],
);

const _rice = Product(
  id: 'riz',
  name: 'Riz',
  category: 'Vivres',
  purchasePrice: 432,
  salePrice: 500,
  quantity: 8,
  alertThreshold: 3,
);

void main() {
  late _Server server;

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await loader.load();
  });

  Future<void> start(WidgetTester tester, String role, {Size? size}) async {
    FlutterSecureStorage.setMockInitialValues({});
    final before = ApiClient.localOnlyMode;
    ApiClient.localOnlyMode = false;
    addTearDown(() => ApiClient.localOnlyMode = before);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size ?? const Size(390, 1100);
    addTearDown(tester.view.reset);
    ApiClient.instance.selectMerchant('boutique-1');
    server = _Server();
    // En premier : la requête ne doit pas attendre une session.
    ApiClient.instance.dio.interceptors.insert(0, server);
    addTearDown(() => ApiClient.instance.dio.interceptors.remove(server));
    Get.reset();
    AppDataBinding().dependencies();
    Get.find<RemoteDataController>().activeRole.value = role;
    Get.find<ProductsController>().products.add(_rice);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        initialRoute: '/vide',
        getPages: [
          GetPage<void>(name: '/vide', page: () => const Scaffold()),
          ...AppPages.pages,
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String route, Object argument) async {
    Get.toNamed<void>(route, arguments: argument);
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await Get.delete<OfflineSyncService>(force: true);
    Get.reset();
  }

  testWidgets('le propriétaire annule une vente du jour', (tester) async {
    await start(tester, 'owner');
    final sales = Get.find<SalesController>()..sales.add(_sale());
    await open(tester, AppRoutes.saleReceipt, sales.sales.single);

    await tester.tap(find.text('Annuler la vente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('rendre'), findsOneWidget);
    await tester.tap(find.text('Garder la vente'));
    await tester.pumpAndSettle();
    expect(server.voided, isEmpty);

    // Refus du serveur : la fenêtre reste ouverte et l’explique.
    server.refusal = 'Une vente ne peut être annulée que le jour même.';
    await tester.tap(find.text('Annuler la vente'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Annuler la vente'));
    await tester.pumpAndSettle();
    expect(find.text(server.refusal!), findsOneWidget);
    expect(sales.sales.single.voided, isFalse);

    server.refusal = null;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Annuler la vente'));
    await tester.pumpAndSettle();
    expect(server.voided.last, endsWith('/sales/vente-1/void'));
    expect(sales.sales.single.voided, isTrue);
    expect(find.text('VENTE ANNULÉE'), findsOneWidget);
    expect(find.text('Annuler la vente'), findsNothing);
    await finish(tester);
  });

  testWidgets('seulement une vente du jour, envoyée, non annulée', (
    tester,
  ) async {
    await start(tester, 'owner');
    final sales = Get.find<SalesController>();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    expect(sales.canVoid(_sale()), isTrue);
    expect(sales.canVoid(_sale(date: yesterday)), isFalse);
    expect(sales.canVoid(_sale(id: null, pending: true)), isFalse);
    expect(sales.canVoid(_sale(voided: true)), isFalse);
    for (final role in ['manager', 'cashier', '']) {
      Get.find<RemoteDataController>().activeRole.value = role;
      expect(sales.canVoid(_sale()), isFalse, reason: role);
    }
    await finish(tester);
  });

  for (final (role, shown) in [('cashier', false), ('stock_manager', true)]) {
    testWidgets('prix d’achat : $role', (tester) async {
      final matcher = shown ? findsOneWidget : findsNothing;
      await start(tester, role, size: const Size(1440, 900));
      await open(tester, AppRoutes.productDetails, _rice);
      expect(find.text('Prix d’achat'), matcher);
      expect(find.text('Bénéfice unitaire'), matcher);
      expect(find.textContaining('Marge'), matcher);
      expect(find.text('Prix de vente'), findsOneWidget);

      await open(tester, AppRoutes.products, '');
      expect(find.text('Prix d’achat'), matcher);
      expect(find.textContaining('432'), matcher);

      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      await tester.tap(find.text('Exporter'));
      await tester.pumpAndSettle();
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      final lines = copied!.split('\n');
      expect(lines.last.contains('432'), shown);
      expect(lines.first.split(';').length, lines.last.split(';').length);
      await finish(tester);
    });
  }

  test('une vente annulée ne compte plus', () {
    final report = ActivityReport(
      sales: [
        _sale(),
        _sale(id: 'vente-2', voided: true),
      ],
      expenses: const [],
      days: 1,
    );
    expect(report.sales, hasLength(1));
    expect(report.revenue, 1000);
    expect(report.profit, 200);

    StockMovement movement(StockMovementType type) => StockMovement(
      id: type.name,
      productId: 'riz',
      productName: 'Riz',
      type: type,
      quantity: 2,
      date: DateTime.now(),
      note: '',
    );
    final stock = StockController(productsController: ProductsController())
      ..movements.addAll([
        movement(StockMovementType.reversal),
        movement(StockMovementType.exit),
      ]);
    expect(
      (stock.exitUnits, stock.todayExitUnits, stock.entryUnits),
      (0, 0, 0),
    );
    stock.selectedFilter.value = StockMovementFilter.exits;
    expect(stock.filteredMovements, hasLength(2));
    expect(stock.filteredMovements.first.signedQuantity, '+2 unités');
  });
}
