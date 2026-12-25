import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../sales/models/sale.dart';
import '../controllers/home_controller.dart';
import 'charts.dart';

/// Accueil mobile en ligne.
class MobileHome extends GetView<HomeController> {
  const MobileHome({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    controller.revision.value;
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final remote = controller.remoteData;
    final today = controller.report(1);
    final indebted = controller.clientsController.clientsWithDebt;
    final recent = controller.latestSales.take(5).toList();
    return MobileColumn(
      children: [
        Text(
          [
            'Bonjour',
            controller.firstName,
            '👋',
          ].where((part) => part.isNotEmpty).join(' '),
          style: text.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          [
            remote.activeMerchantName.value,
            remote.activeMerchantAddress.value,
          ].where((part) => part.isNotEmpty).join(' · '),
          style: text.bodyMedium,
        ),
        const SizedBox(height: 4),
        Text(formatLongDate(DateTime.now()), style: text.bodySmall),
        gap,
        const _ConnectionNotice(),
        gap,
        StatGrid(
          columns: 2,
          gap: 16,
          children: [
            StatCard(
              label: 'Ventes du jour',
              value: formatFcfa(today.revenue),
              note: formatCount(today.sales.length, 'vente'),
            ),
            StatCard(
              label: 'Dépenses du jour',
              value: formatFcfa(controller.expensesController.todayTotal),
              note: _categories(today.expenses.map((item) => item.category)),
            ),
            StatCard(
              label: 'Argent en caisse',
              value: formatFcfa(controller.cashToday),
              note: 'Espèces disponibles',
            ),
            StatCard(
              label: 'Dettes clients',
              value: formatFcfa(controller.clientsController.totalOutstanding),
              note:
                  '${formatCount(indebted, 'client')} concerné${indebted > 1 ? 's' : ''}',
            ),
          ],
        ),
        gap,
        FilledButton(
          onPressed: () => Get.toNamed<void>(AppRoutes.sales),
          child: const Text('Nouvelle vente'),
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Get.toNamed<void>(AppRoutes.products),
                child: const Text('Produits'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => Get.toNamed<void>(AppRoutes.reports),
                child: const Text('Rapports'),
              ),
            ),
          ],
        ),
        gap,
        Text('Activité récente', style: text.titleLarge),
        gap,
        if (recent.isEmpty)
          Text('Aucune vente pour le moment.', style: text.bodyMedium),
        for (final sale in recent) SaleTile(sale),
      ],
    );
  });

  /// Par exemple « Transport, électricité ».
  static String _categories(Iterable<String> categories) {
    if (categories.isEmpty) return 'Aucune dépense';
    final label = categories.toSet().join(', ').toLowerCase();
    return label[0].toUpperCase() + label.substring(1);
  }
}

/// Vente d’une liste mobile, qui ouvre son reçu.
class SaleTile extends StatelessWidget {
  const SaleTile(this.sale, {super.key});

  final Sale sale;

  @override
  Widget build(BuildContext context) => InfoTile(
    icon: Icons.receipt_long_outlined,
    title: 'Vente #${sale.receiptNumber}',
    subtitle: [
      sale.clientName ?? 'Comptoir',
      sale.paymentMethod.label,
      DateUtils.isSameDay(sale.date, DateTime.now())
          ? formatTime(sale.date)
          : formatShortDate(sale.date),
    ].join(' · '),
    trailing: formatFcfa(sale.total),
    onTap: () => Get.toNamed<void>(AppRoutes.saleReceipt, arguments: sale),
  );
}

class _ConnectionNotice extends StatelessWidget {
  const _ConnectionNotice();

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => Get.toNamed<void>(AppRoutes.sync),
    child: Obx(() {
      final sync = Get.find<OfflineSyncService>();
      final pending = sync.pendingCount.value;
      if (sync.syncing.value) {
        return const AppNotice(
          kind: AppNoticeKind.success,
          title: 'Synchronisation en cours',
          message: 'Attente de confirmation du serveur.',
        );
      }
      if (sync.lastError.value.isNotEmpty || sync.conflicts.value > 0) {
        return AppNotice(
          kind: AppNoticeKind.error,
          title: 'Erreur de synchronisation',
          message: sync.lastError.value.isNotEmpty
              ? sync.lastError.value
              : '${formatCount(sync.conflicts.value, 'opération')} à vérifier.',
        );
      }
      if (pending > 0) {
        return AppNotice(
          title: '${formatCount(pending, 'opération')} en attente',
          message: 'Vos données sont enregistrées sur cet appareil.',
        );
      }
      // Ne pas annoncer une confirmation que le serveur n’a jamais donnée.
      return sync.lastSyncAt.value == null
          ? const AppNotice(
              kind: AppNoticeKind.success,
              title: 'Boutique active',
              message: 'Vos données sont enregistrées sur cet appareil.',
            )
          : const AppNotice(
              kind: AppNoticeKind.success,
              title: 'En ligne',
              message: 'Données confirmées par le serveur.',
            );
    }),
  );
}
