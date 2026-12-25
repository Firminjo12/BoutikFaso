import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../controllers/expenses_controller.dart';
import '../models/expense.dart';
import 'expense_form_view.dart';

class ExpensesView extends GetView<ExpensesController> {
  const ExpensesView({super.key});

  static const _allCategories = 'Toutes';

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Dépenses',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(
        () =>
            constraints.maxWidth >= 820 ? _desktop(context) : _mobile(context),
      ),
    ),
  );

  Widget _mobile(BuildContext context) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final expenses = controller.expenses.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final today = [
      for (final item in expenses)
        if (DateUtils.isSameDay(item.date, now)) item,
    ];
    final earlier = [
      for (final item in expenses)
        if (!DateUtils.isSameDay(item.date, now)) item,
    ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          sliver: SliverList.list(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const OverlineLabel('DÉPENSES DU JOUR'),
                      const SizedBox(height: 12),
                      BigAmount(controller.todayTotal),
                      const SizedBox(height: 12),
                      Text(
                        '${formatCount(today.length, 'dépense')} · ${formatWeekdayDate(now)}',
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              gap,
              Row(
                children: [
                  Expanded(child: _weekCard()),
                  const SizedBox(width: 12),
                  Expanded(child: _monthCard()),
                ],
              ),
              gap,
              const FilledButton(
                onPressed: addExpense,
                child: Text('Ajouter une dépense'),
              ),
              gap,
              Text('Catégories', style: text.titleLarge),
              gap,
              Text(
                '${ExpensesController.categories.take(3).join(' · ')}\n'
                '${ExpensesController.categories.skip(3).join(' · ')}',
                style: text.bodyMedium,
              ),
              gap,
              Text('Aujourd’hui', style: text.titleLarge),
              gap,
              if (today.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Aucune dépense enregistrée aujourd’hui.',
                    style: text.bodyMedium,
                  ),
                ),
              for (final item in today) _tile(item, formatTime(item.date)),
              if (earlier.isNotEmpty) ...[
                Text('Historique', style: text.titleLarge),
                gap,
              ],
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          sliver: SliverList.builder(
            itemCount: earlier.length,
            itemBuilder: (context, index) =>
                _tile(earlier[index], formatDate(earlier[index].date)),
          ),
        ),
      ],
    );
  }

  Widget _tile(Expense item, String when) => InfoTile(
    icon: Icons.receipt_long_outlined,
    title: item.category,
    subtitle: '${item.description} · $when',
    trailing: formatFcfa(item.amount),
    onTap: () => _showDetail(item),
  );

  /// Aucune maquette ordinateur n’existe pour les dépenses : mêmes indicateurs
  /// que sur mobile, dans la mise en page de la maquette « Dettes ».
  Widget _desktop(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = controller.expenses
        .where((item) => DateUtils.isSameDay(item.date, now))
        .length;
    final filtered = controller.filteredExpenses;
    final category = controller.selectedFilter.value;
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Une dépense bien suivie, une caisse plus claire.',
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text('Suivez les sorties de caisse.', style: text.bodyMedium),
                ],
              ),
            ),
            const SizedBox(width: 24),
            const SizedBox(
              width: 230,
              child: FilledButton(
                onPressed: addExpense,
                child: Text('Ajouter une dépense'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _card(
                'Dépenses du jour',
                controller.todayTotal,
                '${formatCount(today, 'dépense')} · ${formatWeekdayDate(now)}',
                desktop: true,
              ),
            ),
            const SizedBox(width: 24),
            Expanded(child: _weekCard(desktop: true)),
            const SizedBox(width: 24),
            Expanded(child: _monthCard(desktop: true)),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 210,
                    child: FilterMenuButton<String>(
                      label: category == _allCategories
                          ? 'Toutes catégories'
                          : category,
                      items: {
                        _allCategories: 'Toutes catégories',
                        for (final item in ExpensesController.categories)
                          item: item,
                      },
                      onSelected: (value) =>
                          controller.selectedFilter.value = value,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Aucune dépense à afficher.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                  )
                else
                  _table(filtered),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _table(List<Expense> expenses) => PagedTable<Expense>(
    items: expenses,
    noun: 'dépense',
    columns: const [
      ('Libellé', 260),
      ('Catégorie', 170),
      ('Montant', 140),
      ('Date', 190),
      ('Note', 220),
      ('Actions', 110),
    ],
    cells: (item) => [
      TableText(item.description, weight: FontWeight.w600),
      TableText(item.category),
      TableText(formatFcfa(item.amount)),
      TableText(formatDateTime(item.date)),
      TableText(item.note.isEmpty ? '—' : item.note),
      InkWell(
        onTap: () => _delete(item),
        child: const TableText(
          'Supprimer',
          color: AppColors.primary,
          weight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _card(
    String label,
    int amount,
    String note, {
    required bool desktop,
  }) => StatCard(
    label: label,
    value: formatFcfa(amount),
    note: note,
    height: desktop ? 113 : 132,
    padding: desktop ? 16 : 12,
    labelSize: desktop ? 14 : 12,
  );

  Widget _weekCard({bool desktop = false}) => _card(
    'Cette semaine',
    controller.weekTotal,
    formatDateRange(ExpensesController.weekStart, DateTime.now()),
    desktop: desktop,
  );

  Widget _monthCard({bool desktop = false}) {
    final now = DateTime.now();
    return _card(
      'Ce mois-ci',
      controller.monthTotal,
      formatDateRange(DateTime(now.year, now.month), now),
      desktop: desktop,
    );
  }

  Future<void> _showDetail(Expense item) async {
    final delete = await Get.dialog<bool>(
      AlertDialog(
        title: Text(item.description),
        content: Text(
          [
            '${item.category} · ${formatFcfa(item.amount)}',
            formatDateTime(item.date),
            if (item.note.isNotEmpty) item.note,
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<bool>(result: true),
            child: const Text('Supprimer'),
          ),
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
    if (delete == true) await _delete(item);
  }

  Future<void> _delete(Expense expense) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Supprimer cette dépense ?'),
        content: Text(
          '« ${expense.description} » (${formatFcfa(expense.amount)}) sera '
          'retirée des totaux.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: const Text('Annuler'),
          ),
          FilledButton.tonal(
            onPressed: () => Get.back<bool>(result: true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) controller.deleteExpense(expense.id);
  }
}
