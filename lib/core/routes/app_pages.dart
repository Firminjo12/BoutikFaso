import 'package:get/get.dart';

import '../../modules/auth/views/auth_view.dart';
import '../../modules/auth/views/forgot_password_view.dart';
import '../../modules/auth/views/offline_login_view.dart';
import '../../modules/auth/views/login_view.dart';
import '../../modules/auth/views/register_view.dart';
import '../../modules/auth/views/password_recovery_view.dart';
import '../../modules/auth/views/shop_setup_view.dart';
import '../../modules/cashier/views/cart_view.dart';
import '../../modules/cashier/views/cashier_view.dart';
import '../../modules/cashier/views/payment_view.dart';
import '../../modules/clients/bindings/clients_binding.dart';
import '../../modules/clients/views/client_form_view.dart';
import '../../modules/clients/views/clients_view.dart';
import '../../modules/clients/views/debt_detail_view.dart';
import '../../modules/clients/views/debts_view.dart';
import '../../modules/clients/views/repayment_view.dart';
import '../../modules/clients/views/repayment_confirmation_view.dart';
import '../../modules/expenses/bindings/expenses_binding.dart';
import '../../modules/expenses/views/expense_form_view.dart';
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
import '../../modules/products/views/product_form_dialog.dart';
import '../../modules/products/views/product_saved_view.dart';
import '../../modules/shared/bindings/app_data_binding.dart';
import '../../modules/stock/bindings/stock_binding.dart';
import '../../modules/stock/views/stock_view.dart';
import '../../modules/stock/views/stock_movement_view.dart';
import '../../modules/sync/views/sync_view.dart';
import '../../modules/welcome/views/welcome_view.dart';
import '../../modules/auth/views/create_merchant_view.dart';
import '../../modules/sales/bindings/sales_binding.dart';
import '../../modules/sales/views/sale_confirmation_view.dart';
import '../../modules/sales/views/sale_receipt_view.dart';
import '../../modules/sales/views/credit_client_selection_view.dart';
import '../../modules/sales/views/credit_sale_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final pages = <GetPage<dynamic>>[
    GetPage<void>(name: AppRoutes.welcome, page: () => const WelcomeView()),
    GetPage<void>(name: AppRoutes.auth, page: () => const AuthView()),
    GetPage<void>(name: AppRoutes.login, page: () => const LoginView()),
    GetPage<void>(name: AppRoutes.register, page: () => const RegisterView()),
    GetPage<void>(
      name: AppRoutes.passwordRecovery,
      page: () => const PasswordRecoveryView(),
    ),
    GetPage<void>(name: AppRoutes.shopSetup, page: () => const ShopSetupView()),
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
      name: AppRoutes.productForm,
      page: () => const ProductFormView(),
      binding: ProductsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.productSaved,
      page: () => const ProductSavedView(),
      binding: ProductsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.stock,
      page: () => const StockView(),
      binding: StockBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.stockMovement,
      page: () => const StockMovementView(),
      binding: StockBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.clients,
      page: () => const ClientsView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.clientForm,
      page: () => const ClientFormView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.debts,
      page: () => const DebtsView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.debtDetail,
      page: () => const DebtDetailView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.repayment,
      page: () => const RepaymentView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.repaymentConfirmation,
      page: () => const RepaymentConfirmationView(),
      binding: ClientsBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.expenses,
      page: () => const ExpensesView(),
      binding: ExpensesBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.expenseForm,
      page: () => const ExpenseFormView(),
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
      name: AppRoutes.payment,
      page: () => const PaymentView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.creditClient,
      page: () => const CreditClientSelectionView(),
      binding: AppDataBinding(),
    ),
    GetPage<void>(
      name: AppRoutes.creditSale,
      page: () => const CreditSaleView(),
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
