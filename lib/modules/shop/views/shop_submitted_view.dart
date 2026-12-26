import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/shop_widgets.dart';

/// Confirmation d’envoi du dossier.
class ShopSubmittedView extends StatelessWidget {
  const ShopSubmittedView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Dossier envoyé',
    mobileTab: AppRoutes.home,
    showBack: false,
    child: ShopOutcome(
      badge: Container(
        width: 80,
        height: 80,
        decoration: const BoxDecoration(
          color: AppColors.surfaceTint,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_circle_outline,
          color: AppColors.primary,
          size: 38,
        ),
      ),
      title: 'Dossier envoyé',
      message: Obx(
        () => Text(
          'Notre équipe vérifie '
          '${Get.find<RemoteDataController>().activeMerchantName.value}. '
          'Réponse sous 48 h en général : vous recevrez une notification.',
          textAlign: TextAlign.center,
          style: ShopOutcome.messageStyle,
        ),
      ),
      children: [
        ShopCard(
          padding: const EdgeInsets.all(16),
          child: const Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'En attendant, ajoutez vos produits et votre stock de '
                  'départ.',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.products),
          child: const Text('Préparer mon catalogue'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.home),
          child: const Text('Retour à l’accueil'),
        ),
      ],
    ),
  );
}

/// Mise en page centrée des écrans « Dossier envoyé » et « Boutique validée ».
class ShopOutcome extends StatelessWidget {
  const ShopOutcome({
    required this.badge,
    required this.title,
    required this.message,
    required this.children,
    super.key,
  });

  final Widget badge;
  final String title;
  final Widget message;
  final List<Widget> children;

  static const messageStyle = TextStyle(
    color: AppColors.muted,
    fontSize: 14,
    height: 1.6,
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: badge),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 26,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            message,
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    ),
  );
}
