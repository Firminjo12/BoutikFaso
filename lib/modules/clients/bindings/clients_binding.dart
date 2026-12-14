import 'package:get/get.dart';

import '../../shared/bindings/app_data_binding.dart';
import '../controllers/clients_controller.dart';

class ClientsBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    if (!Get.isRegistered<ClientsController>()) {
      Get.put<ClientsController>(ClientsController(), permanent: true);
    }
  }
}
