import 'package:get/get.dart';

import '../../modules/auth/views/auth_view.dart';
import '../../modules/auth/views/forgot_password_view.dart';
import '../../modules/auth/views/offline_login_view.dart';
import '../../modules/cashier/views/cart_view.dart';
import '../../modules/cashier/views/cashier_view.dart';
import '../../modules/clients/bindings/clients_binding.dart';
import '../../modules/clients/views/clients_view.dart';
import '../../modules/expenses/bindings/expenses_binding.dart';
import '../../modules/expenses/views/expenses_view.dart';
import '../../modules/home/bindings/home_binding.dart';
import '../../modules/home/views/home_view.dart';
import '../../modules/home/views/reports_view.dart';
import '../../modules/home/views/settings_view.dart';
import '../../modules/menu/views/menu_view.dart';
import '../../modules/notifications/views/notifications_view.dart';
import '../../modules/products/bindings/products_binding.dart';
import '../../modules/products/views/products_view.dart';
import '../../modules/products/views/product_details_view.dart';
import '../../modules/shared/bindings/app_data_binding.dart';
import '../../modules/stock/bindings/stock_binding.dart';
import '../../modules/stock/views/stock_view.dart';
import '../../modules/sync/views/sync_view.dart';
import '../../modules/welcome/views/welcome_view.dart';
import '../../modules/auth/views/create_merchant_view.dart';
import '../../modules/sales/bindings/sales_binding.dart';
import '../../modules/sales/views/sale_confirmation_view.dart';
import '../../modules/sales/views/sale_receipt_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final pages = <GetPage<dynamic>>[
    GetPage<void>(name: AppRoutes.welcome, page: () => const WelcomeView()),
    GetPage<void>(name: AppRoutes.auth, page: () => const AuthView()),
    GetPage<void>(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordView(),
    ),
    GetPage<void>(
      name: AppRoutes.offlineLogin,
      page: () => const OfflineLoginView(),
    ),
    GetPage<void>(
      name: AppRoutes.createMerchant,
      page: () => const CreateMerchantView(),
    ),
    GetPage<void>(
      name: AppRoutes.home,
      page: () => const HomeView(),
      binding: HomeBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.sales,
      page: () => const CashierView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.products,
      page: () => const ProductsView(),
      binding: ProductsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.productDetails,
      page: () => const ProductDetailsView(),
      binding: StockBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.stock,
      page: () => const StockView(),
      binding: StockBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.clients,
      page: () => const ClientsView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.debts,
      page: () => const DebtsView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.expenses,
      page: () => const ExpensesView(),
      binding: ExpensesBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.reports,
      page: () => const ReportsView(),
      binding: HomeBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.settings,
      page: () => const SettingsView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.menu,
      page: () => const MenuView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.notifications,
      page: () => const NotificationsView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.sync,
      page: () => const SyncView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.basket,
      page: () => const CartView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.saleConfirmation,
      page: () => const SaleConfirmationView(),
      binding: SalesBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.saleReceipt,
      page: () => const SaleReceiptView(),
      binding: SalesBinding(),
    ),
  ];
}
