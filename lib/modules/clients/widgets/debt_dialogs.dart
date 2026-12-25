import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';
import 'debt_widgets.dart';
import 'repayment_form.dart';

const _width = 560.0;
const _gap = SizedBox(height: 20);
const _mutedLarge = TextStyle(
  color: AppColors.muted,
  fontSize: 16,
  height: 1.4,
);

/// Détail d’une dette sur ordinateur.
Future<void> showDebtDetail(String clientId) =>
    Get.dialog<void>(_DebtDetailDialog(clientId: clientId));

/// Saisie puis confirmation d’un remboursement sur ordinateur.
Future<void> showRepayment({String? clientId}) async {
  final entry = await Get.dialog<ClientTransaction>(
    MockupDialog(
      width: _width,
      children: [
        RepaymentForm(
          clientId: clientId,
          onSaved: (entry) => Get.back<ClientTransaction>(result: entry),
          onCancel: Get.back<void>,
        ),
      ],
    ),
  );
  final client = Get.find<ClientsController>().clientById(entry?.clientId);
  if (entry == null || client == null) return;
  await Get.dialog<void>(_RepaymentSavedDialog(entry: entry, client: client));
}

class _DebtDetailDialog extends StatelessWidget {
  const _DebtDetailDialog({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ClientsController>();
    final client = controller.clientById(clientId);
    if (client == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final debt = controller.debtOf(client);
    final dueDate = debt.dueDate;
    final history = controller.transactionsFor(clientId);
    return MockupDialog(
      width: _width,
      children: [
        Text(client.name, style: text.headlineSmall),
        _gap,
        Text(
          [
            client.phone,
            if (dueDate != null) 'Échéance : ${formatFullDate(dueDate)}',
          ].join(' · '),
          style: text.bodyMedium,
        ),
        _gap,
        DebtStatusTag(debt.status),
        _gap,
        BigAmount(debt.balance),
        _gap,
        Text(
          'Dette initiale : ${formatFcfa(debt.initial)}\n'
          'Déjà remboursé : ${formatFcfa(debt.repaid)}',
          style: _mutedLarge,
        ),
        _gap,
        Text('Historique', style: text.titleLarge),
        _gap,
        Text(
          [
            for (final item in history)
              '${formatShortDate(item.date)} · ${switch (item.type) {
                ClientTransactionType.repayment => 'Remboursement',
                ClientTransactionType.creditSale => 'Vente à crédit',
                ClientTransactionType.paidSale => 'Achat payé',
              }} : ${formatFcfa(item.amount)}',
          ].join('\n'),
          style: text.bodyMedium,
        ),
        _gap,
        if (debt.balance > 0) ...[
          FilledButton(
            onPressed: () {
              Get.back<void>();
              showRepayment(clientId: clientId);
            },
            child: const Text('Enregistrer un remboursement'),
          ),
          _gap,
        ],
        OutlinedButton(onPressed: Get.back<void>, child: const Text('Fermer')),
      ],
    );
  }
}

class _RepaymentSavedDialog extends StatelessWidget {
  const _RepaymentSavedDialog({required this.entry, required this.client});

  final ClientTransaction entry;
  final Client client;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = text.headlineSmall?.copyWith(color: AppColors.primaryDark);
    return MockupDialog(
      width: _width,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.check, color: AppColors.primary),
        ),
        _gap,
        Text('Remboursement enregistré', style: title),
        _gap,
        Text('${formatFcfa(entry.amount)} reçus', style: text.titleLarge),
        _gap,
        Text(
          'Solde restant : ${formatFcfa(client.outstandingBalance)}',
          style: title,
        ),
        _gap,
        Text(client.name, style: _mutedLarge),
        _gap,
        const AppNotice.savedLocally(),
        _gap,
        FilledButton(onPressed: Get.back<void>, child: const Text('Fermer')),
      ],
    );
  }
}
