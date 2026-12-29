import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../shop/controllers/shop_controller.dart';
import '../../shop/shop_access.dart';

class MenuView extends StatelessWidget {
  const MenuView({super.key});

  static const _products = (
    Icons.inventory_2_outlined,
    'Produits',
    'Consulter les prix et les quantités',
    AppRoutes.products,
  );

  static const _items = [
    (
      Icons.people_outline,
      'Clients',
      'Retrouver les achats et coordonnées',
      AppRoutes.clients,
    ),
    (
      Icons.account_balance_wallet_outlined,
      'Dépenses',
      'Suivre les sorties de caisse',
      AppRoutes.expenses,
    ),
    (
      Icons.bar_chart_outlined,
      'Rapports',
      'Lire les chiffres de votre boutique',
      AppRoutes.reports,
    ),
    (
      Icons.notifications_none_outlined,
      'Notifications',
      'Stocks, dettes et sauvegardes',
      AppRoutes.notifications,
    ),
    (
      Icons.sync,
      'Synchronisation',
      'État de connexion et opérations en attente',
      AppRoutes.sync,
    ),
    (
      Icons.settings_outlined,
      'Paramètres',
      'Boutique, compte et préférences',
      AppRoutes.settings,
    ),
  ];

  /// Clients, dépenses et rapports attendent la validation de la boutique.
  static bool _open(String route) {
    if (!ShopAccess.opens(route)) return false;
    if (!Get.isRegistered<ShopController>()) return true;
    final shop = Get.find<ShopController>();
    if (shop.status.value == null || shop.salesOpen) return true;
    return !const [
      AppRoutes.clients,
      AppRoutes.expenses,
      AppRoutes.reports,
    ].contains(route);
  }

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Menu',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        Text(
          'Votre boutique, en un geste.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        for (final (icon, title, subtitle, route) in [
          // Sans l’onglet Stock, les produits s’ouvrent d’ici.
          if (!ShopAccess.opens(AppRoutes.stock)) _products,
          ..._items,
        ])
          if (_open(route))
            LinkCard(
              icon: icon,
              title: title,
              subtitle: subtitle,
              onTap: () => Get.toNamed<void>(route),
            ),
      ],
    ),
  );
}
