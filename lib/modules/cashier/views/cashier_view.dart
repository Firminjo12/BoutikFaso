import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../products/models/product.dart';
import '../../products/widgets/product_image.dart';
import '../controllers/cart_controller.dart';
import '../widgets/current_sale_panel.dart';

class CashierView extends GetView<CartController> {
  const CashierView({super.key});

  static const _allCategories = 'Toutes';

  @override
  Widget build(BuildContext context) => Obx(() {
    final offline = Get.find<OfflineSyncService>().offline.value;
    return AppShell(
      title: offline ? 'Caisse · Hors ligne' : 'Caisse',
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= 900
            ? _desktop(context)
            : offline
            ? _mobileOffline(context, constraints.maxWidth)
            : _mobile(context, constraints.maxWidth),
      ),
    );
  });

  Widget _mobileOffline(BuildContext context, double width) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Le bouton suit la grille, puis reste visible si elle déborde.
        Flexible(
          child: CustomScrollView(
            shrinkWrap: true,
            slivers: [
              SliverList.list(
                children: [
                  const SizedBox(height: 20),
                  Obx(
                    () => AppNotice(
                      title:
                          'Hors ligne · ${formatNumber(Get.find<OfflineSyncService>().pendingCount.value)} en attente',
                      message:
                          'Les prix et le stock sont ceux de cet appareil.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Rechercher un produit',
                    child: _searchField('Riz, eau, sucre…'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Vos produits disponibles',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
              _grid(
                columns: (width / 196).floor().clamp(2, 4),
                spacing: 13,
                availableOnly: true,
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
        Obx(
          () => controller.itemCount == 0
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: FilledButton(
                    onPressed: () => Get.toNamed<void>(AppRoutes.basket),
                    child: Text(
                      'Voir le panier · ${formatFcfa(controller.total)}',
                    ),
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _mobile(BuildContext context, double width) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 20),
            LabeledField(
              label: 'Trouver un produit',
              child: _searchField('Rechercher par nom ou code'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                scannerIcon,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Scanner · bientôt disponible',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _filters(),
            const SizedBox(height: 16),
            _catalogHeader(context, 'À portée de main'),
            const SizedBox(height: 16),
            Obx(
              () => controller.itemCount == 0
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _CartReady(controller: controller),
                    ),
            ),
          ],
        ),
        _grid(columns: (width / 196).floor().clamp(2, 4), spacing: 13),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    ),
  );

  Widget _desktop(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'La caisse, sans détour.',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choisissez les produits. Encaissez. C’est enregistré.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Text(
              formatLongDate(DateTime.now()),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _desktopCatalog(context)),
              const SizedBox(width: 24),
              SizedBox(
                width: 388,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: CurrentSalePanel(controller: controller),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _desktopCatalog(BuildContext context) => CustomScrollView(
    slivers: [
      SliverList.list(
        children: [
          Row(
            children: [
              Expanded(child: _searchField('Rechercher un produit, un code…')),
              const SizedBox(width: 16),
              const Tooltip(message: 'Bientôt disponible', child: scannerIcon),
            ],
          ),
          const SizedBox(height: 20),
          _filters(),
          const SizedBox(height: 20),
          _catalogHeader(context, 'Produits du quotidien'),
          const SizedBox(height: 20),
        ],
      ),
      _grid(columns: 4, spacing: 16, runSpacing: 20),
      SliverList.list(
        children: [
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      scannerIcon,
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Le scanner arrive bientôt',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'En attendant, retrouvez un produit par son code.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Astuce : cliquez sur un produit pour l’ajouter au panier.',
                    style: TextStyle(color: AppColors.primary, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Les stocks affichés correspondent aux données de cet appareil.\n'
            'Le panier reste visible pendant la sélection des produits.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 32),
        ],
      ),
    ],
  );

  Widget _searchField(String hint) => TextFormField(
    // La recherche survit à un changement d’écran : l’afficher.
    initialValue: controller.searchQuery.value,
    onChanged: (value) => controller.searchQuery.value = value,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search),
      prefixIconConstraints: const BoxConstraints(minWidth: 50),
    ),
  );

  Widget _filters() => Obx(
    () => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in [
            _allCategories,
            ...controller.productsController.categories,
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AppFilterChip(
                label: category == _allCategories ? 'Tous' : category,
                selected: controller.selectedCategory.value == category,
                onTap: () => controller.selectedCategory.value = category,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _catalogHeader(BuildContext context, String title) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      Obx(
        () => Text(
          formatCount(controller.filteredProducts.length, 'produit'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    ],
  );

  Widget _grid({
    required int columns,
    required double spacing,
    double runSpacing = 12,
    bool availableOnly = false,
  }) => Obx(() {
    final products = availableOnly
        ? controller.availableProducts
        : controller.filteredProducts;
    if (products.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: Text('Aucun produit trouvé.')),
        ),
      );
    }
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: spacing,
        mainAxisSpacing: runSpacing,
        mainAxisExtent: 180,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) => _ProductCard(
        product: products[index],
        onAdd: () => _addProduct(products[index]),
      ),
    );
  });

  void _addProduct(Product product) {
    if (controller.addProduct(product) || Get.isSnackbarOpen) return;
    Get.snackbar(
      'Stock insuffisant',
      'La quantité disponible pour ${product.name} est déjà dans le panier.',
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onAdd});

  final Product product;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final unavailable = !product.canSell(1);
    return Opacity(
      opacity: unavailable ? 0.5 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: unavailable ? null : onAdd,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: 48,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ProductImage(
                      // Recréer l’image si le produit de la case change.
                      key: ValueKey((product.id, product.imagePath)),
                      imagePath: product.imagePath,
                      imageBytes: product.imageBytes,
                      placeholder: ColoredBox(
                        color: AppColors.surfaceTint,
                        child: Icon(
                          _productIcon(product.category),
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  !product.trackStock
                      ? 'Disponible'
                      : unavailable
                      ? 'Rupture'
                      : '${formatNumber(product.quantity)} en stock',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  formatFcfa(product.salePrice),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Encadré « Votre panier est prêt » de la caisse mobile.
class _CartReady extends StatelessWidget {
  const _CartReady({required this.controller});

  final CartController controller;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surfaceTint,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Votre panier est prêt',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: 12),
        Text(
          controller.lines
              .map((line) => '${line.quantity} × ${line.product.name}')
              .join(' + '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => Get.toNamed<void>(AppRoutes.basket),
          child: Text('Voir le panier · ${formatFcfa(controller.total)}'),
        ),
      ],
    ),
  );
}

IconData _productIcon(String category) => switch (category.toLowerCase()) {
  'vivres' || 'alimentation' => Icons.grain_outlined,
  'boissons' => Icons.local_drink_outlined,
  'hygiène' || 'hygiene' => Icons.soap_outlined,
  _ => Icons.inventory_2_outlined,
};
