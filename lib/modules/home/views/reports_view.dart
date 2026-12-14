import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/section_card.dart';
import '../../expenses/models/expense.dart';
import '../../sales/models/sale.dart';
import '../controllers/home_controller.dart';

class ReportsView extends GetView<HomeController> {
  const ReportsView({super.key});

  static const _periods = ['Aujourd’hui', '7 jours', '30 jours'];

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Rapports',
    child: Obx(() {
      controller.revision.value;
      final period = controller.reportPeriod.value;
      final sales = _salesFor(period);
      final expenses = _expensesFor(period);
      final revenue = sales.fold(0, (sum, sale) => sum + sale.total);
      final cost = expenses.fold(0, (sum, item) => sum + item.amount);
      final margin =
          sales.fold(
            0,
            (sum, sale) =>
                sum +
                sale.lines.fold(
                  0,
                  (lineSum, line) => lineSum + line.estimatedMargin,
                ),
          ) -
          cost;
      final collected = sales
          .where((sale) => sale.paymentMethod != PaymentMethod.credit)
          .fold(0, (sum, sale) => sum + sale.total);
      final chart = _chartData(sales, period);
      final recentSales = sales.toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Comprendre votre activité',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(_periodCaption(period)),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _export(period, recentSales, expenses),
                icon: const Icon(Icons.ios_share_outlined),
                label: const Text('Exporter'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final option in _periods)
                ChoiceChip(
                  label: Text(option),
                  selected: period == option,
                  onSelected: (_) => controller.reportPeriod.value = option,
                ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth < 540
                  ? (constraints.maxWidth - 10) / 2
                  : 230.0;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _Metric(
                    width: width,
                    label: 'Ventes',
                    value: '${sales.length}',
                    icon: Icons.point_of_sale_outlined,
                  ),
                  _Metric(
                    width: width,
                    label: 'Chiffre d’affaires',
                    value: _money(revenue),
                    icon: Icons.trending_up,
                  ),
                  _Metric(
                    width: width,
                    label: 'Bénéfice estimé',
                    value: _money(margin),
                    icon: Icons.insights_outlined,
                  ),
                  _Metric(
                    width: width,
                    label: 'Dépenses',
                    value: _money(cost),
                    icon: Icons.receipt_long_outlined,
                  ),
                  _Metric(
                    width: width,
                    label: 'Montant encaissé',
                    value: _money(collected),
                    icon: Icons.payments_outlined,
                  ),
                  _Metric(
                    width: width,
                    label: 'Crédits ouverts',
                    value: _money(controller.outstandingDebts),
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Ventes · $period',
            subtitle: 'Chiffre d’affaires par jour',
            child: _ReportBars(data: chart),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Dernières transactions',
            subtitle: '${recentSales.length} vente(s) sur la période',
            child: recentSales.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Aucune vente sur cette période.'),
                  )
                : Column(
                    children: [
                      for (final sale in recentSales.take(30))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.receipt_long_outlined,
                            color: AppColors.primary,
                          ),
                          title: Text(sale.receiptNumber),
                          subtitle: Text(
                            '${_date(sale.date)} · ${sale.paymentMethod.label}${sale.clientName == null ? '' : ' · ${sale.clientName}'}',
                          ),
                          trailing: Text(
                            _money(sale.total),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      );
    }),
  );

  List<Sale> _salesFor(String period) {
    final start = _startDate(period);
    final end = DateTime.now();
    return controller.salesController.sales
        .where((sale) => !sale.date.isBefore(start) && !sale.date.isAfter(end))
        .toList();
  }

  List<Expense> _expensesFor(String period) {
    final start = _startDate(period);
    final end = DateTime.now();
    return controller.expensesController.expenses
        .where(
          (expense) =>
              !expense.date.isBefore(start) && !expense.date.isAfter(end),
        )
        .toList();
  }

  DateTime _startDate(String period) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (period) {
      'Aujourd’hui' => today,
      '30 jours' => today.subtract(const Duration(days: 29)),
      _ => today.subtract(const Duration(days: 6)),
    };
  }

  String _periodCaption(String period) {
    final start = _startDate(period);
    return period == 'Aujourd’hui'
        ? formatDate(start)
        : 'Du ${formatDate(start)} au ${formatDate(DateTime.now())}';
  }

  List<({String label, int value})> _chartData(
    List<Sale> sales,
    String period,
  ) {
    final days = period == 'Aujourd’hui'
        ? 1
        : period == '30 jours'
        ? 30
        : 7;
    return List.generate(days, (index) {
      final date = _startDate(period).add(Duration(days: index));
      final total = sales
          .where(
            (sale) =>
                sale.date.year == date.year &&
                sale.date.month == date.month &&
                sale.date.day == date.day,
          )
          .fold(0, (sum, sale) => sum + sale.total);
      final label = period == 'Aujourd’hui'
          ? 'Auj.'
          : period == '7 jours'
          ? const ['Lu', 'Ma', 'Me', 'Je', 'Ve', 'Sa', 'Di'][date.weekday - 1]
          : index % 5 == 0 || index == days - 1
          ? '${date.day}'
          : '';
      return (label: label, value: total);
    }).toList();
  }

  Future<void> _export(
    String period,
    List<Sale> sales,
    List<Expense> expenses,
  ) async {
    final rows = <String>[
      'Type;Date;Référence;Client;Mode;Montant',
      for (final sale in sales)
        'Vente;${formatDate(sale.date)};${sale.receiptNumber};${sale.clientName ?? ''};${sale.paymentMethod.label};${sale.total}',
      for (final expense in expenses)
        'Dépense;${formatDate(expense.date)};${expense.description};;${expense.category};-${expense.amount}',
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    Get.snackbar(
      'Rapport copié',
      'Les données de $period sont prêtes à coller dans un tableur.',
    );
  }

  static String _money(int value) => formatFcfa(value);
  static String _date(DateTime value) => formatDate(value);
}

class _ReportBars extends StatelessWidget {
  const _ReportBars({required this.data});
  final List<({String label, int value})> data;

  @override
  Widget build(BuildContext context) {
    final maxValue = data.fold<int>(
      0,
      (max, item) => item.value > max ? item.value : max,
    );
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final item in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (item.value > 0 && data.length <= 7)
                      Text(
                        formatCompactFcfa(item.value),
                        style: const TextStyle(fontSize: 9),
                      ),
                    const SizedBox(height: 4),
                    Container(
                      height: maxValue == 0
                          ? 4
                          : (item.value / maxValue * 92)
                                .clamp(4, 92)
                                .toDouble(),
                      decoration: BoxDecoration(
                        color: item.value == maxValue && maxValue > 0
                            ? AppColors.primary
                            : const Color(0xFFBDECCF),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(item.label, style: const TextStyle(fontSize: 9)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
  });
  final double width;
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: SectionCard(
      title: label,
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
}
