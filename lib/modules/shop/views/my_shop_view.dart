import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../home/views/account_dialogs.dart';
import '../controllers/shop_controller.dart';
import '../models/shop_application.dart';
import '../shop_access.dart';
import '../widgets/shop_widgets.dart';

/// Paramètres › Ma boutique : coordonnées et état de la vérification.
class MyShopView extends StatelessWidget {
  const MyShopView({super.key});

  @override
  Widget build(BuildContext context) {
    final shop = Get.find<ShopController>();
    final remote = Get.find<RemoteDataController>();
    return AppShell(
      title: 'Ma boutique',
      mobileTab: AppRoutes.menu,
      child: Obx(() {
        final status = shop.status.value ?? ShopStatus.validated;
        final draft = shop.application.value;
        final name = remote.activeMerchantName.value;
        final details = [
          draft.activity,
          remote.activeMerchantAddress.value,
          draft.phone,
        ].where((line) => line.isNotEmpty);
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            ShopCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        color: AppColors.primary,
                      ),
                      const Spacer(),
                      _pill(status, shop.changesPending.value),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final line in details)
                    Text(
                      line,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ShopCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vérification',
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final step in _steps(shop, status, draft))
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: step,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (ShopAccess.opens(AppRoutes.shopInfo)) ..._actions(shop, status),
          ],
        );
      }),
    );
  }

  Widget _pill(ShopStatus status, bool changesPending) => switch (status) {
    ShopStatus.validated when changesPending => const ShopStatusPill.pending(),
    ShopStatus.validated => const ShopStatusPill.validated(),
    ShopStatus.rejected => const ShopStatusPill.rejected(),
    _ => const ShopStatusPill.pending(),
  };

  List<Widget> _steps(
    ShopController shop,
    ShopStatus status,
    ShopApplication draft,
  ) {
    String on(DateTime? date) => date == null ? '' : 'Le ${formatDate(date)}';
    return switch (status) {
      ShopStatus.validated => [
        _Step.done('Identité : CNIB vérifiée', draft.cnibName),
        _Step.done('Dossier boutique validé', on(shop.validatedAt.value)),
        if (shop.changesPending.value)
          const _Step.waiting(
            'Modifications en cours de vérification',
            'Les ventes restent ouvertes pendant ce temps.',
          ),
      ],
      ShopStatus.rejected => [
        _Step.refused('Dossier refusé', shop.rejectionTitle.value),
      ],
      _ => [
        _Step.done(
          'Dossier envoyé',
          shop.submittedAt.value == null
              ? ''
              : 'Le ${formatDateTime(shop.submittedAt.value!)}',
        ),
        const _Step.waiting(
          'Identité : CNIB en attente',
          'Réponse sous 48 h en général',
        ),
      ],
    };
  }

  List<Widget> _actions(ShopController shop, ShopStatus status) =>
      switch (status) {
        ShopStatus.validated => [
          OutlinedButton(
            onPressed: openShopDialog,
            child: const Text('Modifier les informations'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Changer le nom ou l’adresse renvoie la boutique en vérification. '
            'Les ventes restent ouvertes pendant ce temps.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
          ),
          if (shop.changesPending.value) ...[
            const SizedBox(height: 20),
            const DemoDecisionLinks(allowRejection: false),
          ],
        ],
        ShopStatus.rejected => [
          FilledButton(
            onPressed: () => Get.toNamed<void>(AppRoutes.shopIdentity),
            child: const Text('Corriger mon dossier'),
          ),
        ],
        _ => [const DemoDecisionLinks()],
      };
}

class _Step extends StatelessWidget {
  const _Step.done(this.title, this.detail)
    : icon = Icons.check_circle_outline,
      color = AppColors.primary;

  const _Step.waiting(this.title, this.detail)
    : icon = Icons.schedule,
      color = AppColors.warningText;

  const _Step.refused(this.title, this.detail)
    : icon = Icons.highlight_off,
      color = AppColors.error;

  final String title;
  final String detail;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detail.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                detail,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
