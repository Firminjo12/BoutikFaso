import 'package:get/get.dart';

import '../../shared/bindings/app_data_binding.dart';
import '../controllers/products_controller.dart';

class ProductsBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    if (!Get.isRegistered<ProductsController>()) {
      Get.put<ProductsController>(ProductsController(), permanent: true);
    }
  }
}
