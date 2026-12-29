import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../stock/controllers/stock_controller.dart';
import '../../stock/models/stock_movement.dart';
import '../../shop/shop_access.dart';
import '../controllers/products_controller.dart';
import '../models/product.dart';
import '../widgets/product_image.dart';
import 'product_form_dialog.dart';

class ProductDetailsView extends StatefulWidget {
  const ProductDetailsView({super.key});

  @override
  State<ProductDetailsView> createState() => _ProductDetailsViewState();
}

class _ProductDetailsViewState extends State<ProductDetailsView> {
  // Lu une seule fois : `Get.arguments` change dès qu’une autre page s’ouvre.
  final _initial = Get.arguments as Product;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ProductsController>();
    final stock = Get.find<StockController>();
    return AppShell(
      title: 'Détail produit',
      child: Obx(() {
        final product = controller.productById(_initial.id) ?? _initial;
        final movements = stock.movements
            .where((movement) => movement.productId == product.id)
            .toList();
        // Le serveur n’envoie pas le prix d’achat au caissier.
        final showsCost = ShopAccess.opens(AppRoutes.productForm);
        final margin = product.salePrice - product.purchasePrice;
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            _ProductHeader(product: product),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 620 || !showsCost
                    ? 2
                    : 4;
                final width =
                    (constraints.maxWidth - 12 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 16,
                  children: [
                    for (final card in [
                      if (showsCost)
                        StatCard(
                          label: 'Prix d’achat',
                          value: formatFcfa(product.purchasePrice),
                          note: 'Par unité',
                        ),
                      StatCard(
                        label: 'Prix de vente',
                        value: formatFcfa(product.salePrice),
                        note: showsCost
                            ? 'Marge unitaire : ${formatNumber(margin)}'
                            : 'Par unité',
                      ),
                      if (product.trackStock)
                        StatCard(
                          label: 'Stock disponible',
                          value:
                              '${formatNumber(product.quantity)} unité${product.quantity > 1 ? 's' : ''}',
                          note: 'Seuil d’alerte : ${product.alertThreshold}',
                        ),
                      if (showsCost)
                        StatCard(
                          label: 'Bénéfice unitaire',
                          value: formatFcfa(margin),
                          note: 'Estimation hors frais',
                          negative: margin < 0,
                        ),
                    ])
                      SizedBox(width: width, child: card),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            // Le caissier consulte seulement.
            if (ShopAccess.opens(AppRoutes.stockMovement)) ...[
              if (product.trackStock) ...[
                FilledButton(
                  onPressed: () =>
                      _recordMovement(product, StockMovementType.entry),
                  child: const Text('Ajouter du stock'),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => editProduct(product),
                      child: const Text('Modifier'),
                    ),
                  ),
                  if (product.trackStock) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            _recordMovement(product, StockMovementType.exit),
                        child: const Text('Retirer du stock', maxLines: 1),
                      ),
                    ),
                  ],
                ],
              ),
              if (product.trackStock || movements.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Historique des mouvements',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                if (movements.isEmpty)
                  const Text('Aucun mouvement enregistré pour ce produit.'),
                for (final movement in movements.take(8))
                  InfoTile(
                    icon: Icons.inventory_2_outlined,
                    title: movement.type.label,
                    subtitle: movement.summary,
                    trailing: movement.signedQuantity,
                  ),
              ],
            ],
          ],
        );
      }),
    );
  }

  Future<void> _recordMovement(Product product, StockMovementType type) async {
    final recorded = await Get.toNamed<dynamic>(
      AppRoutes.stockMovement,
      arguments: {'productId': product.id, 'type': type},
    );
    if (recorded == true) {
      Get.snackbar(
        'Mouvement enregistré',
        'Le stock de ${product.name} a été mis à jour.',
      );
    }
  }
}

class _ProductHeader extends StatelessWidget {
  const _ProductHeader({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    const placeholder = Icon(
      Icons.inventory_2_outlined,
      color: AppColors.primary,
    );
    final hasImage = product.imagePath != null || product.imageBytes != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.square(
                  dimension: 86,
                  child: ProductImage(
                    imagePath: product.imagePath,
                    imageBytes: product.imageBytes,
                    placeholder: placeholder,
                  ),
                ),
              )
            else
              placeholder,
            const SizedBox(height: 12),
            Text(
              product.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              [
                product.sku,
                product.category,
              ].where((value) => value.isNotEmpty).join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _StockBadge(product: product),
          ],
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = switch (product.stockStatus) {
      ProductStockStatus.available => (
        product.trackStock ? 'En stock' : 'Sans suivi de stock',
        AppColors.surfaceTint,
        AppColors.primary,
      ),
      ProductStockStatus.low => (
        'Stock faible',
        AppColors.warningTint,
        AppColors.warningText,
      ),
      ProductStockStatus.outOfStock => (
        'Rupture',
        AppColors.errorTint,
        AppColors.error,
      ),
    };
    return Container(
      width: 150,
      height: 30,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
