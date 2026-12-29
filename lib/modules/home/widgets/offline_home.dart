import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../shop/shop_access.dart';
import '../../sync/widgets/operation_tile.dart';
import '../controllers/home_controller.dart';

/// Accueil mobile « Hors ligne ».
class OfflineHome extends GetView<HomeController> {
  const OfflineHome({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    controller.revision.value;
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final sync = Get.find<OfflineSyncService>();
    final shop = controller.remoteData.activeMerchantName.value;
    final latest = sync.pendingOperations.reversed.take(3).toList();
    return MobileColumn(
      children: [
        Text(
          'Bonjour ${controller.firstName}'.trim(),
          style: text.headlineSmall,
        ),
        gap,
        Text(
          [if (shop.isNotEmpty) shop, formatDate(DateTime.now())].join(' · '),
          style: text.bodyMedium,
        ),
        gap,
        AppNotice(
          title: 'Mode hors ligne actif',
          message:
              '${formatCount(sync.pendingCount.value, 'opération')} en attente '
              '· Vous pouvez continuer.',
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Ventes du jour',
                value: formatFcfa(controller.revenueToday),
                note: 'Données de cet appareil',
              ),
            ),
            // Le montant déduit les dépenses, que le caissier ne reçoit pas.
            if (ShopAccess.opens(AppRoutes.expenses)) ...[
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Argent en caisse',
                  value: formatFcfa(controller.cashToday),
                  note: 'Espèces disponibles',
                ),
              ),
            ],
          ],
        ),
        gap,
        FilledButton(
          onPressed: () => Get.toNamed<void>(AppRoutes.sales),
          child: const Text('Nouvelle vente hors ligne'),
        ),
        gap,
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tout reste enregistré ici.',
                  style: text.titleLarge?.copyWith(
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Les ventes et les mouvements sont conservés sur cet '
                  'appareil. La synchronisation reprendra au retour '
                  'd’Internet.',
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        gap,
        OutlinedButton(
          onPressed: () => Get.toNamed<void>(AppRoutes.sync),
          child: const Text('Voir les opérations en attente'),
        ),
        gap,
        Text('Dernières opérations', style: text.titleLarge),
        gap,
        if (latest.isEmpty)
          Text('Aucune opération en attente.', style: text.bodyMedium),
        for (final item in latest) OperationTile(item),
      ],
    );
  });
}
