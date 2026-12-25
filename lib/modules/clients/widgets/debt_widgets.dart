import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../models/client.dart';

class DebtStatusTag extends StatelessWidget {
  const DebtStatusTag(this.status, {super.key});

  final DebtStatus status;

  @override
  Widget build(BuildContext context) => StatusTag(
    label: status.label,
    kind: switch (status) {
      DebtStatus.overdue => AppNoticeKind.error,
      DebtStatus.partial => AppNoticeKind.warning,
      DebtStatus.unpaid || DebtStatus.settled => AppNoticeKind.success,
    },
  );
}

/// Cartes « client » et « solde restant » du détail et de la confirmation.
class DebtSummary extends StatelessWidget {
  const DebtSummary({required this.debt, this.highlight = false, super.key});

  final Debt debt;

  /// Solde en rouge.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dueDate = debt.dueDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(debt.client.name, style: text.titleLarge),
                const SizedBox(height: 12),
                Text(debt.client.phone, style: text.bodyMedium),
                const SizedBox(height: 12),
                DebtStatusTag(debt.status),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const OverlineLabel('SOLDE RESTANT'),
                const SizedBox(height: 12),
                BigAmount(
                  debt.balance,
                  color: highlight ? AppColors.error : AppColors.primaryDark,
                ),
                const SizedBox(height: 12),
                Text(
                  'Dette initiale : ${formatFcfa(debt.initial)}',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  'Déjà remboursé : ${formatFcfa(debt.repaid)}',
                  style: text.bodyMedium?.copyWith(color: AppColors.primary),
                ),
                if (dueDate != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Échéance : ${formatFullDate(dueDate)}',
                    style: text.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Historique des crédits, remboursements et achats d’un client.
class DebtHistory extends StatelessWidget {
  const DebtHistory({required this.entries, super.key});

  final List<ClientTransaction> entries;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Historique', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 16),
      if (entries.isEmpty)
        Text(
          'Aucune activité enregistrée.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      for (final entry in entries)
        InfoTile(
          icon: Icons.inventory_2_outlined,
          title: switch (entry.type) {
            ClientTransactionType.repayment => 'Remboursement reçu',
            ClientTransactionType.creditSale => 'Vente à crédit',
            ClientTransactionType.paidSale => 'Achat payé',
          },
          subtitle: [
            formatShortDate(entry.date),
            ?entry.method ?? entry.saleReference,
          ].join(' · '),
          trailing: formatFcfa(
            entry.type == ClientTransactionType.repayment
                ? -entry.amount
                : entry.amount,
          ),
        ),
    ],
  );
}

/// Copie un rappel prêt à coller dans WhatsApp.
Future<void> copyReminder(Debt debt) async {
  final dueDate = debt.dueDate;
  final due = dueDate == null
      ? ''
      : debt.status == DebtStatus.overdue
      ? ' L’échéance était le ${formatFullDate(dueDate)}.'
      : ' L’échéance est le ${formatFullDate(dueDate)}.';
  await Clipboard.setData(
    ClipboardData(
      text:
          'Bonjour ${debt.client.name}, petit rappel : votre solde à régler '
          'est de ${formatFcfa(debt.balance)}.$due Merci.',
    ),
  );
  Get.snackbar('Rappel copié', 'Collez-le dans WhatsApp.');
}
