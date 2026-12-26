import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../cashier/bindings/cashier_binding.dart';
import '../../expenses/controllers/expenses_controller.dart';
import '../../notifications/controllers/notifications_controller.dart';
import '../../shop/controllers/shop_controller.dart';

/// Registers the controllers shared by every authenticated shell screen
/// without forcing a network refresh.
class AppDataBinding extends Bindings {
  @override
  void dependencies() {
    CashierBinding().dependencies();
    if (!Get.isRegistered<ExpensesController>()) {
      Get.put<ExpensesController>(ExpensesController(), permanent: true);
    }
    if (!Get.isRegistered<RemoteDataController>()) {
      Get.put<RemoteDataController>(RemoteDataController(), permanent: true);
    }
    if (!Get.isRegistered<ShopController>()) {
      Get.put<ShopController>(ShopController(), permanent: true);
    }
    if (!Get.isRegistered<NotificationsController>()) {
      Get.put<NotificationsController>(
        NotificationsController(),
        permanent: true,
      );
    }
  }
}
