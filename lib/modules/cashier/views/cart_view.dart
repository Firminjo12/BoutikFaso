import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/cart_controller.dart';

class CartView extends GetView<CartController> {
  const CartView({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppShell(
      title: 'Mon panier',
      child: Obx(() {
        final lines = controller.lines;
        if (Get.find<OfflineSyncService>().offline.value && lines.isNotEmpty) {
          return _offline(text, lines);
        }
        return MobileColumn(
          children: [
            Text(
              lines.isEmpty
                  ? 'Votre panier est vide.'
                  : '${formatCount(controller.itemCount, 'unité')} · ${formatCount(lines.length, 'produit')}',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 16),
            for (final line in lines) ...[
              _CartLineCard(line: line, controller: controller),
              const SizedBox(height: 16),
            ],
            OutlinedButton(
              onPressed: _continueShopping,
              child: const Text('Continuer mes achats'),
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _row(
                        Text('Sous-total', style: text.bodyLarge),
                        Text(
                          formatFcfa(controller.subtotal),
                          style: text.titleMedium,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _row(
                        Text('Remise', style: text.bodyLarge),
                        Text(
                          formatFcfa(-controller.discount.value),
                          style: text.bodyMedium,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _row(
                        Text('Total à payer', style: text.titleMedium),
                        Text(
                          formatFcfa(controller.total),
                          style: text.titleLarge?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: controller.discountTooHigh
                    ? null
                    : () => Get.toNamed<void>(AppRoutes.payment),
                child: const Text('Valider la vente'),
              ),
              const SizedBox(height: 16),
              Text(
                'Le stock sera mis à jour à la validation.',
                style: text.bodySmall,
              ),
            ],
          ],
        );
      }),
    );
  }

  Widget _offline(TextTheme text, List<CartLine> lines) {
    const gap = SizedBox(height: 16);
    return MobileColumn(
      children: [
        const AppNotice(
          title: 'Le panier reste sur cet appareil',
          message: 'Vous pouvez vendre sans connexion Internet.',
        ),
        gap,
        for (final line in lines) ...[
          _CartLineCard(line: line, controller: controller),
          gap,
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BigAmount(controller.total),
                const SizedBox(height: 12),
                Text(
                  [
                    formatCount(controller.itemCount, 'unité'),
                    formatCount(lines.length, 'produit'),
                    if (controller.discount.value > 0)
                      'remise ${formatFcfa(controller.discount.value)}',
                  ].join(' · '),
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        gap,
        FilledButton(
          onPressed: controller.discountTooHigh
              ? null
              : () => Get.toNamed<void>(AppRoutes.payment),
          child: const Text('Valider la vente hors ligne'),
        ),
      ],
    );
  }

  Widget _row(Widget label, Widget value) => Row(
    children: [
      Expanded(child: label),
      value,
    ],
  );

  void _continueShopping() {
    if (Get.previousRoute == AppRoutes.sales) {
      Get.back<void>();
    } else {
      Get.offAllNamed<void>(AppRoutes.sales);
    }
  }
}

class _CartLineCard extends StatelessWidget {
  const _CartLineCard({required this.line, required this.controller});

  final CartLine line;
  final CartController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final id = line.product.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line.product.name, style: text.bodyMedium),
            const SizedBox(height: 8),
            Text(formatFcfa(line.total), style: text.titleLarge),
            Row(
              children: [
                _action(
                  '−',
                  'Réduire la quantité',
                  () => controller.decrease(id),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 24),
                  child: Text('${line.quantity}', style: _style),
                ),
                _action(
                  '+',
                  'Augmenter la quantité',
                  line.product.canSell(line.quantity + 1)
                      ? () => controller.increase(id)
                      : null,
                ),
                const SizedBox(width: 20, child: Text('·', style: _style)),
                _action('Retirer', null, () => controller.remove(id)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _style = TextStyle(
    color: AppColors.primary,
    fontSize: 12,
    height: 1.4,
  );

  /// Texte de 12 px comme sur la maquette, avec une zone d’appui de 36 px.
  Widget _action(String label, String? tooltip, VoidCallback? onTap) {
    final button = InkWell(
      onTap: onTap,
      child: Container(
        height: 36,
        constraints: const BoxConstraints(minWidth: 25),
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: onTap == null
              ? _style.copyWith(color: AppColors.muted)
              : _style,
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
