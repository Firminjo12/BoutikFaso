import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../../products/models/product.dart';
import '../../sales/models/sale.dart';
import '../../shop/shop_access.dart';
import '../controllers/home_controller.dart';
import 'charts.dart';
import 'report_panel.dart';

/// Tableau de bord ordinateur.
class DesktopHome extends GetView<HomeController> {
  const DesktopHome({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Obx(() {
      controller.revision.value;
      final narrow = constraints.maxWidth < 1000;
      const gap = SizedBox(height: 24);
      return ListView(
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
        children: [
          _header(context),
          gap,
          if (!_sells)
            _stock(context)
          else ...[
            _stats(narrow ? 2 : 4),
            gap,
            ChartRow(
              stacked: narrow,
              sideWidth: 376,
              height: 300,
              main: _week(context),
              side: _stock(context),
            ),
            gap,
            ChartRow(
              stacked: narrow,
              sideWidth: 376,
              height: 310,
              main: _transactions(context),
              side: _bestSellers(context),
            ),
          ],
        ],
      );
    }),
  );

  bool get _sells => ShopAccess.opens(AppRoutes.sales);

  Widget _header(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chaque journée compte.', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                [
                  'Bonjour ${controller.firstName}'.trim(),
                  controller.remoteData.activeMerchantName.value,
                  formatLongDate(DateTime.now()),
                ].where((part) => part.isNotEmpty).join(' · '),
                style: text.bodyMedium,
              ),
            ],
          ),
        ),
        if (_sells) ...[
          const SizedBox(width: 24),
          SizedBox(
            width: 190,
            child: FilledButton(
              onPressed: () => Get.toNamed<void>(AppRoutes.sales),
              child: const Text('Nouvelle vente'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _stats(int columns) {
    final today = controller.report(1);
    final expenses = today.expenses.length;
    // Sans les dépenses, le bénéfice serait faux.
    final manages = ShopAccess.opens(AppRoutes.reports);
    final overdue = controller.overdueDebts;
    Widget card(String label, int amount, String note) => StatCard(
      label: label,
      value: formatFcfa(amount),
      note: note,
      height: 113,
      padding: 16,
      labelSize: 14,
    );
    return StatGrid(
      columns: manages ? columns : 2,
      gap: 24,
      children: [
        card(
          'Chiffre d’affaires',
          today.revenue,
          '${formatCount(today.sales.length, 'vente')} aujourd’hui',
        ),
        if (manages)
          card('Bénéfice estimé', today.profit, 'Après coût et dépenses'),
        if (manages)
          card(
            'Dépenses du jour',
            controller.expensesController.todayTotal,
            '${formatCount(expenses, 'dépense')} enregistrée${expenses > 1 ? 's' : ''}',
          ),
        card(
          'Dettes clients',
          controller.clientsController.totalOutstanding,
          [
            formatCount(controller.clientsController.clientsWithDebt, 'client'),
            if (overdue > 0) '${formatNumber(overdue)} en retard',
          ].join(' · '),
        ),
      ],
    );
  }

  Widget _week(BuildContext context) {
    final week = controller.report(7);
    final growth = week.growth;
    final text = Theme.of(context).textTheme;
    return ReportPanel(
      title: week.revenue == 0 || (growth ?? 0) < 0
          ? 'Les ventes de la semaine'
          : 'Une semaine qui avance bien',
      subtitle:
          '${formatFcfa(week.revenue)} de ventes · ${week.rangeLabel} ${week.end.year}',
      trailing: growth == null
          ? null
          : Tooltip(
              message: 'Par rapport aux 7 jours précédents',
              child: Text(
                '${growth > 0 ? '+' : ''}${formatNumber(growth)} %',
                style: text.titleSmall?.copyWith(
                  color: growth < 0 ? AppColors.error : AppColors.primary,
                ),
              ),
            ),
      child: BarChart(points: week.datedPoints, format: formatNumber),
    );
  }

  Widget _stock(BuildContext context) {
    final stock = controller.stockController;
    final products = stock.alertProducts;
    // Une rupture ne doit pas masquer les stocks faibles, ni l’inverse.
    final shown = [
      ...products
          .where((item) => item.stockStatus == ProductStockStatus.low)
          .take(2),
      ...products
          .where((item) => item.stockStatus == ProductStockStatus.outOfStock)
          .take(1),
    ];
    final missing = products.where((item) => !shown.contains(item));
    shown.addAll(missing.take(3 - shown.length).toList());
    final low = stock.lowStockProducts;
    return ReportPanel(
      icon: Icons.inventory_2_outlined,
      title: 'Stock à surveiller',
      subtitle:
          '$low stock${low > 1 ? 's' : ''} faible${low > 1 ? 's' : ''} · ${formatCount(stock.outOfStockProducts, 'rupture')}',
      gap: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Aucun produit en alerte.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          for (final product in shown) _stockLine(context, product),
          if (ShopAccess.opens(AppRoutes.stock))
            OutlinedButton(
              onPressed: () => Get.toNamed<void>(AppRoutes.stock),
              child: const Text('Gérer le stock'),
            ),
        ],
      ),
    );
  }

  Widget _stockLine(BuildContext context, Product product) {
    final text = Theme.of(context).textTheme;
    final out = product.stockStatus == ProductStockStatus.outOfStock;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                Text(
                  out
                      ? '0 restant'
                      : '${formatCount(product.quantity, 'restant')} · seuil ${product.alertThreshold}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            out ? 'Rupture' : 'Stock faible',
            style: text.bodySmall?.copyWith(
              color: out ? AppColors.error : AppColors.warningText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _transactions(BuildContext context) {
    final sales = controller.latestSales;
    final text = Theme.of(context).textTheme;
    Widget row(List<Widget> cells) => Row(
      children: [
        for (final (index, cell) in cells.indexed)
          Expanded(
            flex: const [100, 160, 134, 130, 162][index],
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: cell,
            ),
          ),
      ],
    );
    return ReportPanel(
      title: 'Dernières transactions',
      trailing: InkWell(
        onTap: () => showSalesHistory(sales),
        child: Text(
          'Voir tout →',
          style: text.titleSmall?.copyWith(color: AppColors.primary),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row([
            for (final label in const [
              'Référence',
              'Client / heure',
              'Paiement',
              'Montant',
              'État',
            ])
              Text(
                label,
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
          ]),
          const SizedBox(height: 8),
          if (sales.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Aucune vente pour le moment.',
                style: text.bodyMedium,
              ),
            ),
          for (final sale in sales.take(4))
            InkWell(
              onTap: () =>
                  Get.toNamed<void>(AppRoutes.saleReceipt, arguments: sale),
              child: Container(
                height: 44,
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: row([
                  TableText('#${sale.receiptNumber}', weight: FontWeight.w600),
                  TableText(_clientAndTime(sale)),
                  TableText(sale.paymentMethod.label),
                  TableText(formatFcfa(sale.total)),
                  _syncState(sale),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bestSellers(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = controller.report(1).bestSellers.take(5);
    return ReportPanel(
      title: 'Les incontournables',
      subtitle: 'Produits les plus vendus aujourd’hui',
      gap: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Les ventes du jour apparaîtront ici.',
                style: text.bodyMedium,
              ),
            ),
          for (final (index, item) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${index + 1}'.padLeft(2, '0'),
                      style: text.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        Text(
                          formatCount(item.quantity, 'unité'),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatFcfa(item.revenue),
                    style: text.bodySmall?.copyWith(
                      color: AppColors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Par exemple « Comptoir · 14:32 », avec la date si la vente est ancienne.
String _clientAndTime(Sale sale) => [
  sale.clientName ?? 'Comptoir',
  DateUtils.isSameDay(sale.date, DateTime.now())
      ? formatTime(sale.date)
      : formatShortDate(sale.date),
].join(' · ');

Widget _syncState(Sale sale) {
  final (label, color) = sale.voided
      ? ('Annulée', AppColors.error)
      : sale.pending
      ? ('En attente', AppColors.warningText)
      : ('Synchronisé', AppColors.primary);
  return TableText(label, color: color, weight: FontWeight.w600);
}

/// Toutes les ventes, avec accès à leur reçu.
Future<void> showSalesHistory(List<Sale> sales) => Get.dialog<void>(
  MockupDialog(
    width: 900,
    children: [
      Text('Toutes les ventes', style: Get.textTheme.titleLarge),
      const SizedBox(height: 20),
      if (sales.isEmpty) const Text('Aucune vente pour le moment.'),
      PagedTable<Sale>(
        items: sales,
        noun: 'vente',
        columns: const [
          ('Référence', 110),
          ('Date', 190),
          ('Client', 150),
          ('Paiement', 140),
          ('Montant', 130),
          ('État', 120),
        ],
        onTap: (sale) {
          Get.back<void>();
          Get.toNamed<void>(AppRoutes.saleReceipt, arguments: sale);
        },
        cells: (sale) => [
          TableText('#${sale.receiptNumber}', weight: FontWeight.w600),
          TableText(formatDateTime(sale.date)),
          TableText(sale.clientName ?? 'Comptoir'),
          TableText(sale.paymentMethod.label),
          TableText(formatFcfa(sale.total)),
          _syncState(sale),
        ],
      ),
      const SizedBox(height: 20),
      OutlinedButton(onPressed: Get.back<void>, child: const Text('Fermer')),
    ],
  ),
);
