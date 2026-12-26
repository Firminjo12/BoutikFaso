import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/routes/app_routes.dart';
import 'controllers/shop_controller.dart';
import 'models/shop_application.dart';

/// Ce qu’un écran demande à la boutique pour s’ouvrir.
enum ShopAccessLevel {
  /// Produits et stock : dès l’envoi du dossier.
  catalogue,

  /// Ventes, clients, dettes, dépenses et rapports : boutique validée.
  sales,

  /// Étapes du dossier : pas encore de boutique, ou dossier refusé.
  application,

  /// Ma boutique : un dossier a été envoyé.
  shop,
}

/// Renvoie à l’accueil un écran que l’état de la boutique n’ouvre pas encore.
class ShopAccess extends GetMiddleware {
  ShopAccess(this.level);

  final ShopAccessLevel level;

  static bool allows(ShopAccessLevel level, ShopStatus? status) {
    // État pas encore lu : l’écran se rouvrira depuis l’accueil au besoin.
    if (status == null) return true;
    return switch (level) {
      ShopAccessLevel.catalogue ||
      ShopAccessLevel.shop => status != ShopStatus.none,
      ShopAccessLevel.sales => status == ShopStatus.validated,
      ShopAccessLevel.application =>
        status == ShopStatus.none || status == ShopStatus.rejected,
    };
  }

  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<ShopController>()) return null;
    final status = Get.find<ShopController>().status.value;
    return allows(level, status)
        ? null
        : const RouteSettings(name: AppRoutes.home);
  }
}
