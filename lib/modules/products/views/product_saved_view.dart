import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../models/product.dart';

/// Confirmation mobile après l’ajout d’un produit.
class ProductSavedView extends StatefulWidget {
  const ProductSavedView({super.key});

  @override
  State<ProductSavedView> createState() => _ProductSavedViewState();
}

class _ProductSavedViewState extends State<ProductSavedView> {
  final _product = Get.arguments as Product;

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Produit enregistré',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Produit enregistré',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _product.trackStock
                      ? '${_product.quantity} unités ajoutées au stock local.'
                      : 'Vendu sans suivi de stock.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Prêt pour votre prochaine vente.',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
            child: Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _product.name,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (_product.sku.isNotEmpty) _product.sku,
                          _stockLabel(_product),
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  formatFcfa(_product.salePrice),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const AppNotice.savedLocally(),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () =>
              Get.offNamed<void>(AppRoutes.productDetails, arguments: _product),
          child: const Text('Voir le produit'),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: Get.back<void>,
          child: const Text('Retour aux produits'),
        ),
      ],
    ),
  );
}

/// Confirmation ordinateur après l’ajout d’un produit.
class ProductSavedDialog extends StatelessWidget {
  const ProductSavedDialog({required this.product, super.key});

  final Product product;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.check, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'Produit enregistré',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: AppColors.primaryDark),
            ),
            const SizedBox(height: 20),
            Text(product.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            Text(
              [
                '${_stockLabel(product)} · ${formatFcfa(product.salePrice)}',
                if (product.sku.isNotEmpty) 'Code produit : ${product.sku}',
              ].join('\n'),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 16,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            const AppNotice.savedLocally(),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: Get.back<void>,
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    ),
  );
}

String _stockLabel(Product product) => product.trackStock
    ? '${product.quantity} unités en stock'
    : 'Sans suivi de stock';
