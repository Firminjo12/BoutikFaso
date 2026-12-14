import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';

class AuthPageFrame extends StatelessWidget {
  const AuthPageFrame({
    required this.title,
    required this.child,
    this.showNavigation = false,
    super.key,
  });

  final String title;
  final Widget child;
  final bool showNavigation;

  static const _destinations = [
    (label: 'Accueil', icon: Icons.home_outlined),
    (label: 'Stock', icon: Icons.inventory_2_outlined),
    (label: 'Caisse', icon: Icons.point_of_sale_outlined),
    (label: 'Dettes', icon: Icons.account_balance_wallet_outlined),
    (label: 'Menu', icon: Icons.menu_rounded),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Retour',
        onPressed: () {
          if (Get.key.currentState?.canPop() ?? false) {
            Get.back<void>();
          } else {
            Get.offNamed<void>(AppRoutes.welcome);
          }
        },
        icon: const Icon(Icons.arrow_back),
      ),
      title: Text(title),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => Get.snackbar(
            'Connexion requise',
            'Connectez-vous pour consulter les notifications de votre boutique.',
          ),
          icon: const Icon(Icons.notifications_none_outlined),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: child,
    bottomNavigationBar: showNavigation
        ? NavigationBar(
            selectedIndex: _destinations.length - 1,
            onDestinationSelected: (_) => Get.snackbar(
              'Connexion requise',
              'Connectez-vous pour accéder aux rubriques de votre boutique.',
            ),
            destinations: [
              for (final destination in _destinations)
                NavigationDestination(
                  icon: Icon(destination.icon),
                  label: destination.label,
                ),
            ],
          )
        : null,
  );
}
