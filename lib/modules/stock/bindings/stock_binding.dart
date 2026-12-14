import 'package:get/get.dart';

import '../../products/controllers/products_controller.dart';
import '../../shared/bindings/app_data_binding.dart';
import '../controllers/stock_controller.dart';

class StockBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    if (!Get.isRegistered<ProductsController>()) {
      Get.put<ProductsController>(ProductsController(), permanent: true);
    }
    if (!Get.isRegistered<StockController>()) {
      Get.put<StockController>(
        StockController(productsController: Get.find<ProductsController>()),
        permanent: true,
      );
    }
  }
}
