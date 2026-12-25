import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';
import '../widgets/debt_dialogs.dart';
import '../widgets/debt_widgets.dart';

class DebtsView extends GetView<ClientsController> {
  const DebtsView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Carnet de dettes',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(() {
        final debts = controller.openDebts;
        return constraints.maxWidth >= 820
            ? _desktop(context, debts)
            : _mobile(context, debts);
      }),
    ),
  );

  Widget _mobile(BuildContext context, List<Debt> debts) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final overdue = _overdue(debts);
    final filtered = controller.filterDebts(debts);
    final onlyOverdue = controller.debtStatusFilter.value == DebtStatus.overdue;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        Text('Le carnet qui n’oublie rien.', style: text.titleLarge),
        gap,
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const OverlineLabel('TOTAL À RECOUVRER'),
                const SizedBox(height: 12),
                BigAmount(_total(debts)),
                const SizedBox(height: 12),
                Text(
                  debts.isEmpty
                      ? 'Aucune dette en cours'
                      : '${formatCount(debts.length, 'client')} ${debts.length > 1 ? 'ont' : 'a'} une dette en cours',
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Montant recouvré',
                value: formatFcfa(_sum(controller.repaymentsThisMonth)),
                note: 'Ce mois-ci',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'En retard',
                value: formatFcfa(_total(overdue)),
                note: '${formatCount(overdue.length, 'client')} à relancer',
              ),
            ),
          ],
        ),
        gap,
        LabeledField(
          label: 'Rechercher un client',
          child: _searchField('Nom ou téléphone'),
        ),
        gap,
        Row(
          children: [
            AppFilterChip(
              label: 'Tous',
              selected: !onlyOverdue,
              onTap: () => controller.debtStatusFilter.value = null,
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              selected: onlyOverdue,
              child: InkWell(
                onTap: () =>
                    controller.debtStatusFilter.value = DebtStatus.overdue,
                child: Container(
                  foregroundDecoration: onlyOverdue
                      ? BoxDecoration(
                          border: Border.all(color: AppColors.error),
                          borderRadius: BorderRadius.circular(6),
                        )
                      : null,
                  child: const DebtStatusTag(DebtStatus.overdue),
                ),
              ),
            ),
          ],
        ),
        gap,
        if (filtered.isEmpty) _empty(context),
        for (final debt in filtered) ...[
          InfoTile(
            icon: Icons.inventory_2_outlined,
            title: debt.client.name,
            subtitle: [
              debt.client.phone,
              if (debt.lastActivity != null)
                formatShortDate(debt.lastActivity!),
            ].join(' · '),
            trailing: formatFcfa(debt.balance),
            onTap: () => Get.toNamed<void>(
              AppRoutes.debtDetail,
              arguments: debt.client.id,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: DebtStatusTag(debt.status),
          ),
          gap,
        ],
      ],
    );
  }

  Widget _desktop(BuildContext context, List<Debt> debts) {
    final text = Theme.of(context).textTheme;
    final overdue = _overdue(debts);
    final upcoming = [
      for (final debt in debts)
        if (debt.status != DebtStatus.overdue) debt,
    ];
    final repaid = controller.repaymentsThisMonth;
    final owing = {for (final debt in debts) debt.client.id};
    final settled = repaid.where((item) => !owing.contains(item.clientId));
    final stats = [
      (
        'Solde total',
        _total(debts),
        '${formatCount(debts.length, 'client')} ${debts.length > 1 ? 'concernés' : 'concerné'}',
      ),
      (
        'Montant recouvré',
        _sum(repaid),
        'Ce mois-ci · ${formatFcfa(_sum(settled))} soldés',
      ),
      (
        'En retard',
        _total(overdue),
        '${formatCount(overdue.length, 'client')} à relancer',
      ),
      (
        'Échéances à venir',
        _total(upcoming),
        '${formatCount(upcoming.length, 'client')} à suivre',
      ),
    ];
    final filtered = controller.filterDebts(debts);
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Chaque crédit a son suivi.', style: text.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Un carnet partagé avec votre boutique, pas avec votre mémoire.',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 244,
              child: FilledButton(
                onPressed: debts.isEmpty ? null : showRepayment,
                child: const Text('Enregistrer un paiement'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            for (final (index, (label, value, note)) in stats.indexed) ...[
              if (index > 0) const SizedBox(width: 24),
              Expanded(
                child: StatCard(
                  label: label,
                  value: formatFcfa(value),
                  note: note,
                  height: 113,
                  padding: 16,
                  labelSize: 14,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _filters(filtered),
                const SizedBox(height: 18),
                if (filtered.isEmpty) _empty(context) else _table(filtered),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _filters(List<Debt> filtered) {
    final status = controller.debtStatusFilter.value;
    const periods = {false: 'Toutes échéances', true: 'Ce mois-ci'};
    return Row(
      children: [
        Flexible(flex: 390, child: _searchField('Rechercher un client')),
        const SizedBox(width: 24),
        Flexible(
          flex: 210,
          child: FilterMenuButton<DebtStatus?>(
            label: status?.label ?? 'Tous les statuts',
            items: {
              null: 'Tous les statuts',
              for (final item in DebtStatus.values)
                if (item != DebtStatus.settled) item: item.label,
            },
            onSelected: (value) => controller.debtStatusFilter.value = value,
          ),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 190,
          child: FilterMenuButton<bool>(
            label: periods[controller.debtsDueThisMonth.value]!,
            items: periods,
            onSelected: (value) => controller.debtsDueThisMonth.value = value,
          ),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 180,
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: filtered.isEmpty ? null : () => _export(filtered),
              child: const Text('Exporter', maxLines: 1),
            ),
          ),
        ),
        const Spacer(flex: 44),
      ],
    );
  }

  Widget _table(List<Debt> debts) => PagedTable<Debt>(
    items: debts,
    noun: 'client',
    footer:
        '${formatCount(debts.length, 'client')} · Solde : ${formatFcfa(_total(debts))}',
    onTap: (debt) => showDebtDetail(debt.client.id),
    columns: const [
      ('Client', 232),
      ('Dette initiale', 150),
      ('Remboursé', 150),
      ('Solde', 150),
      ('Échéance', 150),
      ('Statut', 134),
      ('Actions', 120),
    ],
    cells: (debt) => [
      TableText(debt.client.name, weight: FontWeight.w600),
      TableText(formatFcfa(debt.initial)),
      TableText(formatFcfa(debt.repaid)),
      TableText(formatFcfa(debt.balance)),
      TableText(debt.dueDate == null ? '—' : formatDate(debt.dueDate!)),
      TableText(
        debt.status.label,
        color: switch (debt.status) {
          DebtStatus.overdue => AppColors.error,
          DebtStatus.partial => AppColors.warningText,
          DebtStatus.unpaid || DebtStatus.settled => null,
        },
      ),
      const TableText(
        'Détails →',
        color: AppColors.primary,
        weight: FontWeight.w600,
      ),
    ],
  );

  Widget _searchField(String hint) => TextFormField(
    // La recherche survit à un changement d’écran : l’afficher.
    initialValue: controller.debtSearchQuery.value,
    onChanged: (value) => controller.debtSearchQuery.value = value,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search),
      prefixIconConstraints: const BoxConstraints(minWidth: 50),
    ),
  );

  Widget _empty(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      'Aucune dette à afficher.',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  );

  List<Debt> _overdue(List<Debt> debts) => [
    for (final debt in debts)
      if (debt.status == DebtStatus.overdue) debt,
  ];

  int _total(List<Debt> debts) =>
      debts.fold(0, (sum, debt) => sum + debt.balance);

  int _sum(Iterable<ClientTransaction> items) =>
      items.fold(0, (sum, item) => sum + item.amount);

  Future<void> _export(List<Debt> debts) async {
    await Clipboard.setData(
      ClipboardData(
        text: [
          'Client;Téléphone;Dette initiale;Remboursé;Solde;Échéance;Statut',
          for (final debt in debts)
            '${debt.client.name};${debt.client.phone};${debt.initial};${debt.repaid};${debt.balance};${debt.dueDate == null ? '' : formatDate(debt.dueDate!)};${debt.status.label}',
        ].join('\n'),
      ),
    );
    Get.snackbar(
      'Carnet copié',
      'Les dettes affichées sont prêtes à coller dans un tableur.',
    );
  }
}
