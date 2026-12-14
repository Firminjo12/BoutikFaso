import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/section_card.dart';
import '../../stock/controllers/stock_controller.dart';
import '../../stock/models/stock_movement.dart';
import '../../stock/views/stock_movement_dialog.dart';
import '../controllers/products_controller.dart';
import '../models/product.dart';
import '../widgets/product_image.dart';
import 'product_form_dialog.dart';

class ProductDetailsView extends GetView<ProductsController> {
  const ProductDetailsView({super.key});

  @override
  Widget build(BuildContext context) {
    final initial = Get.arguments as Product;
    final stock = Get.find<StockController>();
    return AppShell(
      title: 'Détail produit',
      child: Obx(() {
        final product =
            controller.products.firstWhereOrNull(
              (item) => item.id == initial.id,
            ) ??
            initial;
        final movements = stock.movements
            .where((movement) => movement.productId == product.id)
            .toList();
        final margin = product.salePrice - product.purchasePrice;
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            SectionCard(
              title: 'Fiche produit',
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 66,
                      height: 66,
                      child: ProductImage(
                        imagePath: product.imagePath,
                        imageBytes: product.imageBytes,
                        placeholder: const ColoredBox(
                          color: AppColors.surfaceTint,
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.primary,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            product.sku,
                            product.category,
                          ].where((value) => value.isNotEmpty).join(' · '),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        _StockBadge(status: product.stockStatus),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final tileWidth = constraints.maxWidth < 520
                    ? (constraints.maxWidth - 10) / 2
                    : (constraints.maxWidth - 30) / 4;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Metric(
                      width: tileWidth,
                      title: 'Prix d’achat',
                      value: formatFcfa(product.purchasePrice),
                      note: 'Par unité',
                    ),
                    _Metric(
                      width: tileWidth,
                      title: 'Prix de vente',
                      value: formatFcfa(product.salePrice),
                      note: 'Prix client',
                    ),
                    _Metric(
                      width: tileWidth,
                      title: 'Stock disponible',
                      value: '${product.quantity}',
                      note: 'Seuil d’alerte : ${product.alertThreshold}',
                    ),
                    _Metric(
                      width: tileWidth,
                      title: 'Bénéfice unitaire',
                      value: formatFcfa(margin),
                      note: 'Avant autres frais',
                      isNegative: margin < 0,
                    ),
                  ],
                );
              },
            ),
            if (product.description.isNotEmpty) ...[
              const SizedBox(height: 14),
              SectionCard(
                title: 'Description',
                child: Text(product.description),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () =>
                  _recordMovement(product, StockMovementType.entry),
              icon: const Icon(Icons.add_box_outlined),
              label: const Text('Ajouter du stock'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _edit(product),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Modifier'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _recordMovement(product, StockMovementType.exit),
                    icon: const Icon(Icons.remove_circle_outline),
                    label: const Text('Retirer du stock'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SectionCard(
              title: 'Historique des mouvements',
              child: movements.isEmpty
                  ? const Text('Aucun mouvement enregistré pour ce produit.')
                  : Column(
                      children: [
                        for (final movement in movements.take(8))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              movement.type == StockMovementType.entry
                                  ? Icons.add_circle_outline
                                  : Icons.remove_circle_outline,
                              color: movement.type == StockMovementType.entry
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            title: Text(_movementLabel(movement.type)),
                            subtitle: Text(
                              '${formatDate(movement.date)}${movement.note.isEmpty ? '' : ' · ${movement.note}'}',
                            ),
                            trailing: Text(
                              '${movement.type == StockMovementType.entry ? '+' : '-'}${movement.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _edit(Product product) async {
    final updated = await Get.dialog<Product>(
      ProductFormDialog(product: product),
    );
    if (updated != null) controller.saveProduct(updated);
  }

  Future<void> _recordMovement(Product product, StockMovementType type) async {
    final recorded = await Get.dialog<bool>(
      StockMovementDialog(productId: product.id, type: type),
    );
    if (recorded == true) {
      Get.snackbar(
        'Mouvement enregistré',
        'Le stock de ${product.name} a été mis à jour.',
      );
    }
  }

  static String _movementLabel(StockMovementType type) => switch (type) {
    StockMovementType.entry => 'Entrée de stock',
    StockMovementType.exit => 'Sortie de stock',
    StockMovementType.loss => 'Perte enregistrée',
  };
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.width,
    required this.title,
    required this.value,
    required this.note,
    this.isNegative = false,
  });

  final double width;
  final String title;
  final String value;
  final String note;
  final bool isNegative;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: SectionCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: isNegative ? AppColors.error : AppColors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.status});
  final ProductStockStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      ProductStockStatus.available => ('En stock', AppColors.success),
      ProductStockStatus.low => ('Stock faible', AppColors.warning),
      ProductStockStatus.outOfStock => ('Rupture', AppColors.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 12)),
    );
  }
}
