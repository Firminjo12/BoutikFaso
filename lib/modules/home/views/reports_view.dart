import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../sales/models/sale.dart';
import '../controllers/home_controller.dart';
import '../models/activity_report.dart';
import '../widgets/charts.dart';
import '../widgets/mobile_home.dart';
import '../widgets/report_panel.dart';

class ReportsView extends GetView<HomeController> {
  const ReportsView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Rapports',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(() {
        controller.revision.value;
        final report = controller.report(controller.reportPeriod.value.days);
        return MediaQuery.sizeOf(context).width >= 900
            ? _desktop(context, report, constraints.maxWidth < 1000)
            : _mobile(context, report);
      }),
    ),
  );

  Widget _mobile(BuildContext context, ActivityReport report) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    final highest = report.points.fold(
      0,
      (value, item) => item.value > value ? item.value : value,
    );
    final sales = report.sales.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return MobileColumn(
      children: [
        Text('Comprendre votre activité', style: text.headlineSmall),
        gap,
        Row(
          children: [
            for (final (index, period) in ReportPeriod.values.indexed) ...[
              if (index > 0) const SizedBox(width: 6),
              Expanded(child: _periodButton(period)),
            ],
          ],
        ),
        gap,
        StatGrid(
          columns: 2,
          gap: 12,
          runGap: 16,
          children: [
            StatCard(
              label: 'Chiffre d’affaires',
              value: formatFcfa(report.revenue),
              note: report.days == 1
                  ? 'Sur la journée'
                  : 'Sur les ${report.days} derniers jours',
            ),
            StatCard(
              label: 'Bénéfice estimé',
              value: formatFcfa(report.profit),
              note: 'Après coût et dépenses',
            ),
            StatCard(
              label: 'Dépenses',
              value: formatFcfa(report.runningCosts),
              note: 'Hors achats de stock',
            ),
            StatCard(
              label: 'Ventes',
              value: formatNumber(report.sales.length),
              note: 'Panier moyen : ${formatNumber(report.averageBasket)}',
            ),
          ],
        ),
        gap,
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ventes · ${report.rangeLabel}', style: text.titleMedium),
                const SizedBox(height: 12),
                Text(
                  'En milliers de FCFA · maximum ${formatThousands(highest)}',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 12),
                BarChart(points: report.points, format: formatThousands),
              ],
            ),
          ),
        ),
        gap,
        _payments(context, report),
        gap,
        _costs(context, report),
        gap,
        _monthly(context, report),
        gap,
        Text('Dernières transactions', style: text.titleLarge),
        gap,
        if (sales.isEmpty)
          Text('Aucune vente sur cette période.', style: text.bodyMedium),
        for (final sale in sales.take(30)) SaleTile(sale),
      ],
    );
  }

  Widget _periodButton(ReportPeriod period) {
    final selected = controller.reportPeriod.value == period;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          backgroundColor: selected ? AppColors.surfaceTint : null,
          side: selected ? BorderSide.none : null,
        ),
        onPressed: () => controller.reportPeriod.value = period,
        child: FittedBox(child: Text(period.label, maxLines: 1)),
      ),
    );
  }

  Widget _desktop(BuildContext context, ActivityReport report, bool narrow) {
    const gap = SizedBox(height: 24);
    final text = Theme.of(context).textTheme;
    final range = report.days == 1
        ? formatFullDate(report.end)
        : '${report.rangeLabel} ${report.end.year}';
    Widget card(String label, String value, String note) => StatCard(
      label: label,
      value: value,
      note: note,
      height: 113,
      padding: 16,
      labelSize: 14,
    );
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
                    'Les bons chiffres, les bonnes décisions.',
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Une vue simple de votre activité et de votre rentabilité.',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 230,
              child: FilterMenuButton<ReportPeriod>(
                label: range,
                items: {
                  for (final period in ReportPeriod.values)
                    period: period == ReportPeriod.today
                        ? period.label
                        : '${period.days} derniers jours',
                },
                onSelected: (period) => controller.reportPeriod.value = period,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 140,
              child: FilledButton(
                onPressed: () => _export(report, range),
                child: const Text('Exporter'),
              ),
            ),
          ],
        ),
        gap,
        StatGrid(
          columns: narrow ? 2 : 4,
          gap: 24,
          children: [
            card(
              'Chiffre d’affaires',
              formatFcfa(report.revenue),
              '${formatCount(report.sales.length, 'vente')} · ${report.days == 1 ? 'aujourd’hui' : '${report.days} derniers jours'}',
            ),
            card(
              'Bénéfice estimé',
              formatFcfa(report.profit),
              '${formatNumber(report.revenue)} − ${formatNumber(report.cost)} − ${formatNumber(report.runningCosts)}',
            ),
            card(
              'Dépenses',
              formatFcfa(report.runningCosts),
              'Hors coût des produits',
            ),
            card(
              'Marge brute estimée',
              report.revenue == 0
                  ? '—'
                  : '${formatDecimal(report.grossMargin * 100 / report.revenue, 1)} %',
              '${formatFcfa(report.grossMargin)} avant dépenses',
            ),
          ],
        ),
        gap,
        ChartRow(
          stacked: narrow,
          sideWidth: 408,
          height: 300,
          main: ReportPanel(
            title: report.days == 1 ? 'Ventes du jour' : 'Ventes quotidiennes',
            subtitle: '$range · En milliers de FCFA',
            trailing: Text(
              formatFcfa(report.revenue),
              style: text.titleLarge?.copyWith(color: AppColors.primaryDark),
            ),
            gap: 24,
            child: LineChart(points: report.points, format: formatThousands),
          ),
          side: _payments(context, report),
        ),
        gap,
        ChartRow(
          stacked: narrow,
          sideWidth: 408,
          height: 280,
          main: _monthly(context, report),
          side: _costs(context, report),
        ),
        gap,
        Text(
          'Bénéfice estimé = ventes − coût des produits vendus − dépenses, '
          'hors achats de stock. ${formatMonth(report.end)} est un mois en '
          'cours, non comparable directement à un mois complet.',
          style: text.bodySmall,
        ),
      ],
    );
  }

  Widget _payments(BuildContext context, ActivityReport report) {
    const colors = [AppColors.primary, Color(0xFFF59E0B), AppColors.muted];
    final text = Theme.of(context).textTheme;
    final total = report.paidTotal;
    final methods = report.paidByMethod.entries.toList();
    return ReportPanel(
      title: 'Comment vos clients paient',
      subtitle: 'Sur ${formatFcfa(total)} de ventes encaissées',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 24,
              child: total == 0
                  ? const ColoredBox(
                      color: AppColors.border,
                      child: SizedBox.expand(),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, entry) in methods.indexed)
                          if (entry.value > 0)
                            Expanded(
                              flex: entry.value,
                              child: ColoredBox(color: colors[index]),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          for (final (index, entry) in methods.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  // Relie chaque ligne à sa couleur dans la barre.
                  Container(width: 8, height: 8, color: colors[index]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(entry.key.label, style: text.titleSmall),
                  ),
                  Text(formatFcfa(entry.value), style: text.titleSmall),
                  SizedBox(
                    width: 60,
                    child: Text(
                      '${total == 0 ? 0 : (entry.value * 100 / total).round()} %',
                      textAlign: TextAlign.right,
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          Text(
            'Les ventes à crédit sont suivies à part.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _monthly(BuildContext context, ActivityReport report) {
    final months = report.monthly;
    final first = months.first.month;
    final last = months.last.month;
    final millions = months.any((item) => item.value >= 1000000);
    final start = first.year == last.year
        ? formatMonth(first)
        : '${formatMonth(first)} ${first.year}';
    return ReportPanel(
      title: 'Revenus mensuels',
      subtitle:
          '$start–${formatMonth(last).toLowerCase()} ${last.year} · En ${millions ? 'millions' : 'milliers'} de FCFA',
      trailing: Text(
        '${formatMonth(last)} en cours',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      gap: 8,
      child: BarChart(
        height: 112,
        points: [
          for (final item in months)
            (label: formatShortMonth(item.month), value: item.value),
        ],
        format: (value) => millions
            ? formatDecimal(value / 1000000, 2)
            : formatThousands(value),
      ),
    );
  }

  Widget _costs(BuildContext context, ActivityReport report) {
    final text = Theme.of(context).textTheme;
    final costs = report.costsByCategory;
    return ReportPanel(
      title: 'Où va votre argent ?',
      subtitle: '${formatFcfa(report.runningCosts)} · ${report.rangeLabel}',
      gap: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (costs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Aucune dépense sur cette période.',
                style: text.bodyMedium,
              ),
            ),
          for (final item in costs) ...[
            Row(
              children: [
                Expanded(child: Text(item.label, style: text.bodySmall)),
                Text(
                  formatFcfa(item.value),
                  style: text.bodySmall?.copyWith(
                    color: AppColors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            FractionallySizedBox(
              widthFactor: .55 * item.value / costs.first.value,
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text('Hors coût des marchandises vendues.', style: text.bodySmall),
        ],
      ),
    );
  }

  Future<void> _export(ActivityReport report, String range) async {
    final rows = <String>[
      'Type;Date;Référence;Client;Mode;Montant',
      for (final sale in report.sales)
        'Vente;${formatDate(sale.date)};${sale.receiptNumber};${sale.clientName ?? ''};${sale.paymentMethod.label};${sale.total}',
      for (final expense in report.expenses)
        'Dépense;${formatDate(expense.date)};${expense.description};;${expense.category};-${expense.amount}',
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    Get.snackbar(
      'Rapport copié',
      'Les données du $range sont prêtes à coller dans un tableur.',
    );
  }
}
