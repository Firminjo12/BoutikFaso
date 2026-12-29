import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/api/remote_data_controller.dart';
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

  static const _sales = {
    AppRoutes.sales,
    AppRoutes.basket,
    AppRoutes.payment,
    AppRoutes.creditClient,
    AppRoutes.creditSale,
    AppRoutes.saleConfirmation,
    AppRoutes.saleReceipt,
    AppRoutes.clients,
    AppRoutes.clientForm,
    AppRoutes.debts,
    AppRoutes.debtDetail,
    AppRoutes.repayment,
    AppRoutes.repaymentConfirmation,
  };
  static const _management = {
    AppRoutes.expenses,
    AppRoutes.expenseForm,
    AppRoutes.reports,
  };
  static const _stock = {
    AppRoutes.stock,
    AppRoutes.stockMovement,
    AppRoutes.productForm,
    AppRoutes.productSaved,
  };
  static const _application = {
    AppRoutes.shopInfo,
    AppRoutes.shopIdentity,
    AppRoutes.shopReview,
  };

  /// Écrans que le serveur refuserait à ce rôle. Simple confort d’affichage :
  /// c’est le serveur qui contrôle les droits. Rôle inconnu : tout est montré.
  static bool roleOpens(String route, String role) => switch (role) {
    'manager' => !_application.contains(route),
    'cashier' => ![
      _application,
      _management,
      _stock,
    ].any((routes) => routes.contains(route)),
    'stock_manager' => ![
      _application,
      _management,
      _sales,
    ].any((routes) => routes.contains(route)),
    _ => true,
  };

  /// Même question pour le rôle en cours. Suivi par `Obx`.
  static bool opens(String route) =>
      !Get.isRegistered<RemoteDataController>() ||
      roleOpens(route, Get.find<RemoteDataController>().activeRole.value);

  @override
  RouteSettings? redirect(String? route) {
    if (route != null && !opens(Uri.parse(route).path)) {
      return const RouteSettings(name: AppRoutes.home);
    }
    if (!Get.isRegistered<ShopController>()) return null;
    final status = Get.find<ShopController>().status.value;
    return allows(level, status)
        ? null
        : const RouteSettings(name: AppRoutes.home);
  }
}
