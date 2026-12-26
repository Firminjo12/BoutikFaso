import 'dart:async';

import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../shared/bindings/app_data_binding.dart';
import '../../shop/controllers/shop_controller.dart';
import '../controllers/home_controller.dart';

class HomeBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    if (!Get.isRegistered<HomeController>()) {
      Get.put<HomeController>(HomeController(), permanent: true);
    }
    final shop = Get.find<ShopController>();
    if (shop.status.value == null) unawaited(shop.load());
    final sync = Get.find<OfflineSyncService>();
    unawaited(sync.restorePendingOperations().then((_) => sync.syncNow()));
    unawaited(Get.find<RemoteDataController>().loadFromServer());
  }
}
