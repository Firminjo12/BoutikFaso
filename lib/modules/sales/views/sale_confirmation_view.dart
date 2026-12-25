import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../clients/models/client.dart';
import '../../clients/widgets/debt_widgets.dart';
import '../controllers/sales_controller.dart';
import '../models/sale.dart';
import 'sale_receipt_view.dart';

class SaleConfirmationView extends GetView<SalesController> {
  const SaleConfirmationView({super.key});

  @override
  Widget build(BuildContext context) {
    final arguments = Get.arguments;
    final sale = arguments is Sale ? arguments : controller.sales.firstOrNull;
    final credit = sale?.paymentMethod == PaymentMethod.credit;
    return AppShell(
      title: credit ? 'Dette créée' : 'Vente enregistrée',
      mobileTab: credit ? AppRoutes.debts : null,
      child: sale == null
          ? const Center(child: Text('Aucune vente à afficher.'))
          : credit
          ? _CreditSale(sale: sale)
          : Obx(
              () => sale.pending && Get.find<OfflineSyncService>().offline.value
                  ? _OfflineSale(sale: sale)
                  : _PaidSale(sale: sale),
            ),
    );
  }
}

class _CreditSale extends StatelessWidget {
  const _CreditSale({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final dueDate = sale.dueDate;
    return MobileColumn(
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.check, color: AppColors.primary),
        ),
        gap,
        Text(
          'La dette est enregistrée.',
          style: text.headlineSmall?.copyWith(color: AppColors.primaryDark),
        ),
        gap,
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sale.clientName ?? 'Client', style: text.titleLarge),
                const SizedBox(height: 12),
                BigAmount(sale.total),
                const SizedBox(height: 12),
                if (dueDate != null) ...[
                  Text(
                    'À rembourser avant le ${formatFullDate(dueDate)}',
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                ],
                const DebtStatusTag(DebtStatus.unpaid),
              ],
            ),
          ),
        ),
        gap,
        if (sale.pending) ...[
          const AppNotice(
            title: 'Enregistré sur cet appareil',
            message: 'La créance attend la confirmation du serveur.',
          ),
          gap,
        ],
        Text(
          'Le stock a été décrémenté. Votre caisse espèces reste inchangée.',
          style: text.bodyMedium,
        ),
        gap,
        FilledButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.debts),
          child: const Text('Voir le carnet de dettes'),
        ),
        gap,
        OutlinedButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.sales),
          child: const Text('Nouvelle vente'),
        ),
      ],
    );
  }
}

class _OfflineSale extends StatelessWidget {
  const _OfflineSale({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final pending = Get.find<OfflineSyncService>().pendingCount;
    return MobileColumn(
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.check, color: AppColors.primary),
        ),
        gap,
        Text(
          'Vente enregistrée\nsur cet appareil',
          style: text.headlineSmall?.copyWith(color: AppColors.primaryDark),
        ),
        gap,
        BigAmount(sale.total),
        gap,
        Text(sale.summary, style: text.bodyMedium),
        gap,
        Obx(
          () => AppNotice(
            title: '${formatCount(pending.value, 'opération')} en attente',
            message: 'Cette vente n’est pas encore synchronisée.',
          ),
        ),
        gap,
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'La caisse et le stock locaux sont à jour.',
                  style: text.titleMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  'Attendez la confirmation du serveur avant de considérer '
                  'cette vente comme synchronisée.',
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        gap,
        FilledButton(
          onPressed: () => Get.toNamed<void>(AppRoutes.sync),
          child: const Text('Voir les opérations en attente'),
        ),
        gap,
        OutlinedButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.sales),
          child: const Text('Nouvelle vente'),
        ),
      ],
    );
  }
}

class _PaidSale extends StatelessWidget {
  const _PaidSale({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    return MobileColumn(
      top: 46,
      children: [
        const Icon(Icons.check, color: AppColors.primary),
        gap,
        Text(
          'Vente enregistrée\navec succès',
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(color: AppColors.primaryDark),
        ),
        const SizedBox(height: 12),
        Text(
          'Merci ! Votre caisse et votre stock sont à jour sur cet appareil.',
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        const SizedBox(height: 28),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                BigAmount(sale.total, alignment: Alignment.center),
                const SizedBox(height: 12),
                Text(
                  sale.summary,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  'Vente #${sale.receiptNumber} · ${formatDate(sale.date)}, ${formatTime(sale.date)}',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ),
        gap,
        if (sale.pending) ...[const AppNotice.savedLocally(), gap],
        FilledButton(
          onPressed: () => Get.offAllNamed<void>(AppRoutes.sales),
          child: const Text('Nouvelle vente'),
        ),
        gap,
        OutlinedButton(
          onPressed: () =>
              Get.toNamed<void>(AppRoutes.saleReceipt, arguments: sale),
          child: const Text('Voir le reçu'),
        ),
        gap,
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide.none),
          onPressed: () => shareReceipt(sale),
          child: const Text('Partager le reçu'),
        ),
      ],
    );
  }
}
