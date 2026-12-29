import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../../shop/shop_access.dart';
import '../controllers/products_controller.dart';
import '../models/product.dart';
import 'category_manager_dialog.dart';
import 'product_form_dialog.dart';

const _allCategories = 'Toutes les catégories';

class ProductsView extends GetView<ProductsController> {
  const ProductsView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Produits',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(
        () =>
            constraints.maxWidth >= 820 ? _desktop(context) : _mobile(context),
      ),
    ),
  );

  Widget _mobile(BuildContext context) {
    final filtered = controller.filteredProducts;
    final (:low, :out) = _alerts(controller.products);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total produits',
                value: formatNumber(controller.products.length),
                note: formatCount(controller.categories.length, 'catégorie'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Alertes stock',
                value: '${low + out}',
                note:
                    '${formatCount(low, 'faible')} · ${formatCount(out, 'rupture')}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const LabeledField(
          label: 'Rechercher',
          child: _SearchField(hint: 'Nom, catégorie ou code'),
        ),
        const SizedBox(height: 16),
        if (_edits) ...const [
          FilledButton(
            onPressed: addProduct,
            child: Text('Ajouter un produit'),
          ),
          SizedBox(height: 16),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in [_allCategories, ...controller.categories])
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
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          const _EmptyProducts()
        else
          for (final product in filtered)
            _ProductTile(
              product: product,
              onOpen: () => _openProduct(product),
              onDelete: _edits ? () => _deleteProduct(product) : null,
            ),
      ],
    );
  }

  Widget _desktop(BuildContext context) {
    final products = controller.products;
    final (:low, :out) = _alerts(products);
    final units = products.fold<int>(0, (sum, item) => sum + item.stockUnits);
    final stats = [
      (
        'Produits référencés',
        formatNumber(products.length),
        formatCount(controller.categories.length, 'catégorie'),
      ),
      ('Unités en stock', formatNumber(units), 'Tous produits confondus'),
      ('Stock faible', formatCount(low, 'produit'), 'À réapprovisionner'),
      ('En rupture', formatCount(out, 'produit'), 'Vente indisponible'),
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
                    'Un stock clair, des ventes sereines.',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gérez vos références, vos prix et vos seuils d’alerte.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            if (_edits) ...const [
              SizedBox(width: 24),
              SizedBox(
                width: 215,
                child: FilledButton(
                  onPressed: addProduct,
                  child: Text('Ajouter un produit'),
                ),
              ),
            ],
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
                  value: value,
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
                _filters(),
                const SizedBox(height: 18),
                if (controller.filteredProducts.isEmpty)
                  const _EmptyProducts()
                else
                  _ProductTable(
                    products: controller.filteredProducts,
                    onOpen: _openProduct,
                    onDelete: _edits ? _deleteProduct : null,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _filters() {
    const manage = '__manage__';
    final category = controller.selectedCategory.value;
    return Row(
      children: [
        const Flexible(
          flex: 390,
          child: _SearchField(hint: 'Nom du produit ou SKU'),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 210,
          child: FilterMenuButton<String>(
            label: category == _allCategories ? 'Toutes catégories' : category,
            items: {
              _allCategories: 'Toutes catégories',
              for (final item in controller.categories) item: item,
              if (_edits) manage: 'Gérer les catégories…',
            },
            onSelected: (value) => value == manage
                ? Get.dialog<void>(const CategoryManagerDialog())
                : controller.selectedCategory.value = value,
          ),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 190,
          child: FilterMenuButton<ProductStatusFilter>(
            label: _statusLabels[controller.selectedStatus.value]!,
            items: _statusLabels,
            onSelected: (value) => controller.selectedStatus.value = value,
          ),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 180,
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _export,
              child: const Text('Exporter', maxLines: 1),
            ),
          ),
        ),
        const Spacer(flex: 44),
      ],
    );
  }

  static const _statusLabels = {
    ProductStatusFilter.all: 'Tous les états',
    ProductStatusFilter.available: 'En stock',
    ProductStatusFilter.low: 'Stock faible',
    ProductStatusFilter.outOfStock: 'Rupture',
  };

  Future<void> _export() async {
    final rows = [
      'Produit;SKU;Catégorie;${_edits ? 'Prix d’achat;' : ''}Prix de vente;Quantité;État',
      for (final item in controller.filteredProducts)
        '${item.name};${item.sku};${item.category};${_edits ? '${item.purchasePrice};' : ''}${item.salePrice};${item.trackStock ? item.quantity : ''};${_status(item).$1}',
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    Get.snackbar(
      'Catalogue copié',
      'Les produits affichés sont prêts à coller dans un tableur.',
    );
  }

  void _openProduct(Product product) =>
      Get.toNamed<void>(AppRoutes.productDetails, arguments: product);

  Future<void> _deleteProduct(Product product) async {
    if (product.stockUnits > 0) {
      await Get.dialog<void>(
        AlertDialog(
          title: const Text('Stock restant'),
          content: Text(
            '« ${product.name} » a encore ${product.quantity} unité(s). '
            'Enregistrez une sortie ou une perte dans le stock avant de le supprimer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back<void>(),
              child: const Text('Fermer'),
            ),
            FilledButton.icon(
              onPressed: () {
                Get.back<void>();
                Get.toNamed<void>(AppRoutes.stock);
              },
              icon: const Icon(Icons.warehouse_outlined),
              label: const Text('Ouvrir le stock'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Supprimer ce produit ?'),
        content: Text('« ${product.name} » sera retiré du catalogue.'),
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
    if (confirmed == true) {
      if (controller.deleteProduct(product.id)) {
        Get.snackbar(
          'Produit supprimé',
          '${product.name} a été retiré du catalogue.',
        );
      } else {
        Get.snackbar(
          'Suppression impossible',
          'Le produit a du stock restant ou a déjà été supprimé.',
        );
      }
    }
  }
}

/// Le caissier consulte le catalogue sans le modifier.
bool get _edits => ShopAccess.opens(AppRoutes.productForm);

({int low, int out}) _alerts(List<Product> products) => (
  low: products
      .where((item) => item.stockStatus == ProductStockStatus.low)
      .length,
  out: products
      .where((item) => item.stockStatus == ProductStockStatus.outOfStock)
      .length,
);

(String, Color) _status(Product product) => switch (product.stockStatus) {
  ProductStockStatus.available => (
    product.trackStock ? 'En stock' : 'Sans suivi',
    AppColors.text,
  ),
  ProductStockStatus.low => ('Stock faible', AppColors.warningText),
  ProductStockStatus.outOfStock => ('Rupture', AppColors.error),
};

class _SearchField extends StatefulWidget {
  const _SearchField({required this.hint});

  final String hint;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _products = Get.find<ProductsController>();
  late final _text = TextEditingController(text: _products.searchQuery.value);
  late final Worker _worker;

  @override
  void initState() {
    super.initState();
    // La recherche peut aussi venir de l’en-tête ordinateur.
    _worker = ever(_products.searchQuery, (value) {
      if (_text.text != value) _text.text = value;
    });
  }

  @override
  void dispose() {
    _worker.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    onChanged: (value) => _products.searchQuery.value = value,
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search),
      prefixIconConstraints: const BoxConstraints(minWidth: 50),
    ),
  );
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({
    required this.product,
    required this.onOpen,
    required this.onDelete,
  });

  final Product product;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onOpen,
      // La maquette ne montre pas d’action sur la ligne : la suppression
      // reste accessible par appui long.
      onLongPress: onDelete,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 15, 20, 15),
        child: Row(
          children: [
            const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.trackStock
                        ? '${formatNumber(product.quantity)} en stock'
                        : 'Sans suivi de stock',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatFcfa(product.salePrice),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProductTable extends StatelessWidget {
  const _ProductTable({
    required this.products,
    required this.onOpen,
    required this.onDelete,
  });

  final List<Product> products;
  final ValueChanged<Product> onOpen;
  final ValueChanged<Product>? onDelete;

  @override
  Widget build(BuildContext context) => PagedTable<Product>(
    items: products,
    noun: 'produit',
    onTap: onOpen,
    columns: [
      ('Produit', 196),
      ('SKU', 100),
      ('Catégorie', 142),
      // Le serveur n’envoie pas le prix d’achat au caissier.
      if (onDelete != null) ('Prix d’achat', 126),
      ('Prix de vente', 126),
      ('Qté', 54),
      ('État', 126),
      ('Actions', 216),
    ],
    cells: (product) {
      final (status, statusColor) = _status(product);
      return [
        TableText(product.name, weight: FontWeight.w600),
        TableText(product.sku.isEmpty ? '—' : product.sku),
        TableText(product.category),
        if (onDelete != null) TableText(formatFcfa(product.purchasePrice)),
        TableText(formatFcfa(product.salePrice)),
        TableText(product.trackStock ? formatNumber(product.quantity) : '—'),
        TableText(status, color: statusColor),
        Row(
          children: [
            if (onDelete != null)
              InkWell(
                onTap: () => editProduct(product),
                child: const TableText(
                  'Modifier',
                  color: AppColors.primary,
                  weight: FontWeight.w600,
                ),
              ),
            PopupMenuButton<void>(
              tooltip: 'Autres actions',
              padding: EdgeInsets.zero,
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => onOpen(product),
                  child: const Text('Voir le produit'),
                ),
                if (onDelete case final onDelete?)
                  PopupMenuItem(
                    onTap: () => onDelete(product),
                    child: const Text('Supprimer'),
                  ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: TableText(
                  '···',
                  color: AppColors.primary,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ];
    },
  );
}

class _EmptyProducts extends StatelessWidget {
  const _EmptyProducts();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 34),
    child: Column(
      children: [
        Text(
          'Aucun produit trouvé',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Essayez un autre filtre ou ajoutez un produit.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}
