import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../sales/controllers/checkout_flow.dart';
import '../../sales/controllers/sales_controller.dart';
import '../../sales/models/sale.dart';
import '../../sales/views/sale_saved_dialog.dart';
import '../controllers/cart_controller.dart';

/// Panneau « Vente en cours » de la caisse ordinateur : panier, remise et
/// encaissement.
class CurrentSalePanel extends StatefulWidget {
  const CurrentSalePanel({required this.controller, super.key});

  final CartController controller;

  @override
  State<CurrentSalePanel> createState() => _CurrentSalePanelState();
}

class _CurrentSalePanelState extends State<CurrentSalePanel> {
  late final _cart = widget.controller;
  late final _discount = TextEditingController(
    text: _cart.discount.value == 0 ? '' : formatNumber(_cart.discount.value),
  );
  final _received = TextEditingController();
  final _sync = Get.find<OfflineSyncService>();
  PaymentMethod _selected = PaymentMethod.cash;

  /// Hors ligne, un paiement Mobile Money ne peut pas être vérifié.
  PaymentMethod get _method =>
      _sync.offline.value ? PaymentMethod.cash : _selected;
  int? _amountReceived;
  bool _saving = false;

  @override
  void dispose() {
    _discount.dispose();
    _received.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Obx(() {
        final text = Theme.of(context).textTheme;
        final lines = _cart.lines;
        final total = _cart.total;
        final change = (_amountReceived ?? total) - total;
        final cash = _method == PaymentMethod.cash;
        final ready = lines.isNotEmpty && !_cart.discountTooHigh && !_saving;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Vente en cours', style: text.titleLarge)),
                Text(
                  '#${Get.find<SalesController>().nextReceiptNumber}',
                  style: text.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              [
                'Client comptoir',
                formatCount(_cart.itemCount, 'unité'),
                formatCount(lines.length, 'produit'),
              ].join(' · '),
              style: text.bodySmall,
            ),
            const SizedBox(height: 8),
            if (lines.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Votre panier est vide.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
              ),
              const Divider(),
            ],
            for (final line in lines) _line(line),
            const SizedBox(height: 8),
            _smallLabel('Remise (FCFA)'),
            AmountField(
              controller: _discount,
              errorText: _cart.discountTooHigh
                  ? 'La remise dépasse le sous-total.'
                  : null,
              onChanged: (value) => _cart.discount.value = value ?? 0,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text('Sous-total', style: text.bodyMedium)),
                Text(formatFcfa(_cart.subtotal), style: text.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('Total', style: text.titleLarge),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      formatFcfa(total),
                      style: text.headlineSmall?.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Mode de paiement', style: text.titleSmall),
            const SizedBox(height: 8),
            if (_sync.offline.value) ...[
              _methodButton(PaymentMethod.cash),
              const SizedBox(height: 8),
              _methodButton(PaymentMethod.orangeMoney),
            ] else
              Row(
                children: [
                  Expanded(child: _methodButton(PaymentMethod.cash)),
                  const SizedBox(width: 8),
                  Expanded(child: _methodButton(PaymentMethod.orangeMoney)),
                ],
              ),
            const SizedBox(height: 8),
            _methodButton(PaymentMethod.moovMoney),
            const SizedBox(height: 8),
            if (cash) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _smallLabel('Reçu (FCFA)'),
                        AmountField(
                          controller: _received,
                          hint: formatNumber(total),
                          errorText: change < 0 ? 'Montant insuffisant' : null,
                          onChanged: (value) =>
                              setState(() => _amountReceived = value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('À rendre', style: text.bodySmall),
                          const SizedBox(height: 8),
                          Text(
                            formatFcfa(change < 0 ? 0 : change),
                            style: text.titleLarge?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: ready && (!cash || change >= 0) ? _validate : null,
              child: Text('Valider · ${formatFcfa(total)}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: ready
                  ? () => Get.toNamed<void>(AppRoutes.creditClient)
                  : null,
              child: const Text('Vente à crédit'),
            ),
            const SizedBox(height: 8),
            Text(
              'La vente sera d’abord enregistrée sur cet appareil.',
              style: text.bodySmall,
            ),
          ],
        );
      }),
    ),
  );

  Widget _smallLabel(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      label,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );

  Widget _methodButton(PaymentMethod method) => ChoiceButton(
    label: method.label,
    selected: _method == method,
    onSelected: _sync.offline.value && method != PaymentMethod.cash
        ? null
        : () => setState(() {
            _selected = method;
            _amountReceived = null;
            _received.clear();
          }),
  );

  Widget _line(CartLine line) {
    final text = Theme.of(context).textTheme;
    final id = line.product.id;
    Widget action(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 38, height: 36),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          color: AppColors.primary,
          onPressed: onPressed,
          icon: Icon(icon, size: 18, weight: 700),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                line.product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
            ),
            const SizedBox(width: 8),
            Text(formatFcfa(line.total), style: text.titleSmall),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                '${line.quantity} × ${formatFcfa(line.product.salePrice)}',
                style: text.bodySmall,
              ),
            ),
            // Aligne la croix sur le bord droit des montants.
            Transform.translate(
              offset: const Offset(10, 0),
              child: Row(
                children: [
                  action(
                    'Réduire la quantité',
                    Icons.remove,
                    () => _cart.decrease(id),
                  ),
                  action(
                    'Augmenter la quantité',
                    Icons.add,
                    line.product.canSell(line.quantity + 1)
                        ? () => _cart.increase(id)
                        : null,
                  ),
                  action(
                    'Retirer du panier',
                    Icons.close,
                    () => _cart.remove(id),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
      ],
    );
  }

  Future<void> _validate() async {
    setState(() => _saving = true);
    final sale = await recordSale(
      CheckoutPayment(
        method: _method,
        amountReceived: _method == PaymentMethod.cash
            ? _amountReceived ?? _cart.total
            : null,
      ),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (sale == null) return;
      _selected = PaymentMethod.cash;
      _amountReceived = null;
      _received.clear();
      _discount.clear();
    });
    if (sale != null) await Get.dialog<void>(SaleSavedDialog(sale: sale));
  }
}
