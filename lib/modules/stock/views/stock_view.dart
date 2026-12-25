import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../controllers/stock_controller.dart';
import '../models/stock_movement.dart';

class StockView extends GetView<StockController> {
  const StockView({super.key});

  static const _recentCount = 20;

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Stock',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(
        () =>
            constraints.maxWidth >= 820 ? _desktop(context) : _mobile(context),
      ),
    ),
  );

  Widget _mobile(BuildContext context) {
    final movements = controller.movements;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text(
          'Gardez toujours une longueur d’avance.',
          style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4),
        ),
        const SizedBox(height: 16),
        _pair(_unitsCard(), _watchCard()),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _addMovement,
          child: const Text('Nouveau mouvement'),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _openProducts,
          child: const Text('Voir les produits'),
        ),
        const SizedBox(height: 16),
        _pair(_entriesCard(), _exitsCard()),
        const SizedBox(height: 16),
        Text(
          'Mouvements récents',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (movements.isEmpty)
          const _EmptyMovements()
        else
          for (final movement in movements.take(_recentCount))
            InfoTile(
              icon: Icons.inventory_2_outlined,
              title: movement.productName,
              subtitle: movement.summary,
              trailing: movement.signedQuantity,
            ),
      ],
    );
  }

  /// Aucune maquette ordinateur n’existe pour le stock : mêmes indicateurs que
  /// sur mobile, dans la mise en page de la maquette « Produits ».
  Widget _desktop(BuildContext context) {
    final movements = controller.filteredMovements;
    const filters = {
      StockMovementFilter.all: 'Tous',
      StockMovementFilter.entries: 'Entrées',
      StockMovementFilter.exits: 'Sorties',
      StockMovementFilter.losses: 'Pertes',
    };
    final stats = [
      _unitsCard(desktop: true),
      _watchCard(desktop: true),
      _entriesCard(desktop: true),
      _exitsCard(desktop: true),
    ];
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
                    'Mettre à jour le stock',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gardez toujours une longueur d’avance.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            OutlinedButton(
              onPressed: _openProducts,
              child: const Text('Voir les produits'),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 215,
              child: FilledButton(
                onPressed: _addMovement,
                child: const Text('Nouveau mouvement'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            for (final (index, card) in stats.indexed) ...[
              if (index > 0) const SizedBox(width: 24),
              Expanded(child: card),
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
                Text(
                  'Mouvements récents',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in filters.entries)
                      AppFilterChip(
                        label: entry.value,
                        selected: controller.selectedFilter.value == entry.key,
                        onTap: () =>
                            controller.selectedFilter.value = entry.key,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                if (movements.isEmpty)
                  const _EmptyMovements()
                else
                  PagedTable<StockMovement>(
                    items: movements,
                    noun: 'mouvement',
                    columns: const [
                      ('Produit', 220),
                      ('Type', 110),
                      ('Quantité', 130),
                      ('Date', 190),
                      ('Motif et note', 340),
                    ],
                    cells: (movement) => [
                      TableText(movement.productName, weight: FontWeight.w600),
                      TableText(
                        movement.type.label,
                        color: movement.type == StockMovementType.loss
                            ? AppColors.warningText
                            : null,
                      ),
                      TableText(movement.signedQuantity),
                      TableText(formatDateTime(movement.date)),
                      TableText(movement.note.isEmpty ? '—' : movement.note),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pair(Widget first, Widget second) => Row(
    children: [
      Expanded(child: first),
      const SizedBox(width: 12),
      Expanded(child: second),
    ],
  );

  Widget _card(String label, String value, String note, bool desktop) =>
      StatCard(
        label: label,
        value: value,
        note: note,
        height: desktop ? 113 : 132,
        padding: desktop ? 16 : 12,
        labelSize: desktop ? 14 : 12,
      );

  Widget _unitsCard({bool desktop = false}) => _card(
    'Unités en stock',
    formatNumber(controller.totalUnits),
    formatCount(controller.productsController.products.length, 'référence'),
    desktop,
  );

  Widget _watchCard({bool desktop = false}) {
    final low = controller.lowStockProducts;
    final out = controller.outOfStockProducts;
    return _card(
      'À surveiller',
      formatCount(low + out, 'produit'),
      '${formatCount(low, 'faible')} · ${formatCount(out, 'rupture')}',
      desktop,
    );
  }

  Widget _entriesCard({bool desktop = false}) {
    final units = controller.todayEntryUnits;
    return _card(
      'Entrées du jour',
      units == 0 ? '0' : '+${formatNumber(units)}',
      'Approvisionnement',
      desktop,
    );
  }

  Widget _exitsCard({bool desktop = false}) {
    final units = controller.todayExitUnits + controller.todayLossUnits;
    return _card(
      'Sorties du jour',
      units == 0 ? '0' : formatNumber(-units),
      'Ventes et pertes',
      desktop,
    );
  }

  void _openProducts() => Get.toNamed<void>(AppRoutes.products);

  Future<void> _addMovement() async {
    final recorded = await Get.toNamed<dynamic>(AppRoutes.stockMovement);
    if (recorded != true) return;
    Get.snackbar(
      'Mouvement enregistré',
      'Le stock du produit a été mis à jour.',
    );
  }
}

class _EmptyMovements extends StatelessWidget {
  const _EmptyMovements();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        Text(
          'Aucun mouvement enregistré',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Les entrées, sorties et pertes apparaîtront ici.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}
