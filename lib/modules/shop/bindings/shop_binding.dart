import 'dart:async';

import 'package:get/get.dart';

import '../../shared/bindings/app_data_binding.dart';
import '../controllers/shop_controller.dart';

/// Écrans du dossier de boutique : mêmes services que le reste de l’app, et
/// dossier relu si l’app redémarre sur l’un d’eux (rechargement de la page).
class ShopBinding extends AppDataBinding {
  @override
  void dependencies() {
    super.dependencies();
    final shop = Get.find<ShopController>();
    if (shop.status.value == null) unawaited(shop.load());
  }
}
