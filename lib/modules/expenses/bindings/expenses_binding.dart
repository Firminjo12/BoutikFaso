import 'package:get/get.dart';

import '../../shared/bindings/app_data_binding.dart';
import '../controllers/expenses_controller.dart';

class ExpensesBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    if (!Get.isRegistered<ExpensesController>()) {
      Get.put<ExpensesController>(ExpensesController(), permanent: true);
    }
  }
}
