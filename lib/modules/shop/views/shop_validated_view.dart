import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/shop_widgets.dart';
import 'shop_submitted_view.dart';

/// Boutique validée : tout s’ouvre.
class ShopValidatedView extends StatelessWidget {
  const ShopValidatedView({super.key});

  static const _opened = [
    'Caisse et ventes ouvertes',
    'Carnet de dettes ouvert',
    'Dépenses et rapports ouverts',
  ];

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Boutique validée',
    mobileTab: AppRoutes.home,
    showBack: false,
    child: ShopOutcome(
      badge: Container(
        width: 100,
        height: 100,
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(
          color: AppColors.surfaceTint,
          shape: BoxShape.circle,
        ),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check_rounded, color: Colors.white, size: 40),
        ),
      ),
      title: 'Votre boutique est validée !',
      message: Obx(
        () => Text(
          '${Get.find<RemoteDataController>().activeMerchantName.value} est '
          'prête à vendre.',
          textAlign: TextAlign.center,
          style: ShopOutcome.messageStyle,
        ),
      ),
      children: [
        ShopCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            children: [
              for (final line in _opened)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        color: AppColors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        line,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.sales),
          child: const Text('Faire ma première vente'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.products),
          child: const Text(
            'Voir mon catalogue',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
