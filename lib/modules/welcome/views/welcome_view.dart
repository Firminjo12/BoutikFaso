import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';

class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key});

  static const _destinations = [
    (label: 'Accueil', icon: Icons.home_outlined),
    (label: 'Stock', icon: Icons.inventory_2_outlined),
    (label: 'Caisse', icon: Icons.point_of_sale_outlined),
    (label: 'Dettes', icon: Icons.account_balance_wallet_outlined),
    (label: 'Menu', icon: Icons.menu_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Connexion',
          onPressed: _openWorkspace,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('BoutikFaso'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openWorkspace,
            icon: const Icon(Icons.notifications_none_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                children: [
                  const Spacer(),
                  const Icon(
                    Icons.storefront_outlined,
                    color: AppColors.success,
                    size: 38,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'BoutikFaso',
                    style: TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Votre boutique,\nmieux organisée.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 20,
                      height: 1.4,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _openWorkspace,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Commencer',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Conçu pour votre commerce.\nDisponible même sans connexion.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destinations.length - 1,
        onDestinationSelected: (_) => _openWorkspace(),
        destinations: [
          for (final destination in _destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              label: destination.label,
            ),
        ],
      ),
    );
  }

  static void _openWorkspace() => Get.toNamed<void>(AppRoutes.auth);
}
