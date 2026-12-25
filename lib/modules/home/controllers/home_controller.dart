import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../clients/models/client.dart';
import '../../expenses/controllers/expenses_controller.dart';
import '../../products/controllers/products_controller.dart';
import '../../sales/controllers/sales_controller.dart';
import '../../sales/models/sale.dart';
import '../../stock/controllers/stock_controller.dart';
import '../models/activity_report.dart';

/// Chiffres de l’accueil et des rapports. Ils sont calculés sur les données de
/// l’appareil, qui contiennent aussi les opérations pas encore envoyées.
class HomeController extends GetxController {
  final revision = 0.obs;
  final reportPeriod = ReportPeriod.week.obs;
  final List<Worker> _workers = [];

  @override
  void onInit() {
    super.onInit();
    _workers.addAll([
      ever(salesController.sales, (_) => _refreshDashboard()),
      ever(expensesController.expenses, (_) => _refreshDashboard()),
      ever(clientsController.clients, (_) => _refreshDashboard()),
      ever(clientsController.transactions, (_) => _refreshDashboard()),
      ever(productsController.products, (_) => _refreshDashboard()),
    ]);
  }

  void _refreshDashboard() => revision.value++;

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    super.onClose();
  }

  SalesController get salesController => Get.find<SalesController>();
  ExpensesController get expensesController => Get.find<ExpensesController>();
  ClientsController get clientsController => Get.find<ClientsController>();
  ProductsController get productsController => Get.find<ProductsController>();
  StockController get stockController => Get.find<StockController>();
  RemoteDataController get remoteData => Get.find<RemoteDataController>();

  ActivityReport report(int days) => ActivityReport(
    sales: salesController.sales,
    expenses: expensesController.expenses,
    days: days,
  );

  /// Prénom de l’utilisateur, vide s’il n’est pas connu.
  String get firstName =>
      remoteData.activeUserName.value.trim().split(' ').first;

  int get revenueToday => report(1).revenue;

  /// Espèces encaissées aujourd’hui, dépenses du jour déduites.
  int get cashToday {
    final today = report(1);
    final repayments = clientsController.transactions
        .where(
          (item) =>
              item.type == ClientTransactionType.repayment &&
              item.method == PaymentMethod.cash.label &&
              !item.date.isBefore(today.start),
        )
        .fold(0, (sum, item) => sum + item.amount);
    return today.paidByMethod[PaymentMethod.cash]! +
        repayments -
        expensesController.todayTotal;
  }

  int get overdueDebts => clientsController.openDebts
      .where((debt) => debt.status == DebtStatus.overdue)
      .fold(0, (sum, debt) => sum + debt.balance);

  /// Ventes, de la plus récente à la plus ancienne.
  List<Sale> get latestSales =>
      salesController.sales.toList()..sort((a, b) => b.date.compareTo(a.date));
}
