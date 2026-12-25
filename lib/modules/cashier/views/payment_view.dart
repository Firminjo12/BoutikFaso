import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../sales/controllers/checkout_flow.dart';
import '../../sales/models/sale.dart';
import '../controllers/cart_controller.dart';

class PaymentView extends StatefulWidget {
  const PaymentView({super.key});

  @override
  State<PaymentView> createState() => _PaymentViewState();
}

class _PaymentViewState extends State<PaymentView> {
  final _cart = Get.find<CartController>();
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
    _received.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Obx(() => _sync.offline.value ? _offline(context) : _online(context));

  Widget _offline(BuildContext context) => AppShell(
    title: 'Paiement hors ligne',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final total = _cart.total;
      final change = (_amountReceived ?? total) - total;
      final ready = _cart.itemCount > 0 && !_cart.discountTooHigh && !_saving;
      return MobileColumn(
        children: [
          BigAmount(total),
          gap,
          const AppNotice(
            title: 'Paiement en espèces',
            message:
                'Les paiements Mobile Money ne sont pas vérifiables dans '
                'l’application hors ligne.',
          ),
          gap,
          ChoiceButton(
            label: PaymentMethod.cash.label,
            showRadio: true,
            selected: true,
            onSelected: () {},
          ),
          gap,
          for (final method in const [
            PaymentMethod.orangeMoney,
            PaymentMethod.moovMoney,
          ]) ...[
            ChoiceButton(
              label: method.label,
              selected: false,
              onSelected: null,
            ),
            gap,
          ],
          _receivedField(total, change),
          gap,
          Text(
            'Monnaie à rendre : ${formatFcfa(change < 0 ? 0 : change)}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.primary),
          ),
          gap,
          FilledButton(
            onPressed: ready && change >= 0 ? _confirm : null,
            child: const Text('Enregistrer sur cet appareil'),
          ),
          gap,
          // Absent de la maquette hors ligne, ajouté à la demande : la dette
          // est enregistrée sur l’appareil comme une vente payée.
          OutlinedButton(
            onPressed: ready
                ? () => Get.toNamed<void>(AppRoutes.creditClient)
                : null,
            child: const Text('Vente à crédit'),
          ),
        ],
      );
    }),
  );

  Widget _receivedField(int total, int change) => LabeledField(
    label: 'Montant reçu (FCFA)',
    child: AmountField(
      controller: _received,
      hint: formatNumber(total),
      errorText: change < 0 ? 'Le montant reçu doit couvrir le total.' : null,
      onChanged: (value) => setState(() => _amountReceived = value),
    ),
  );

  Widget _online(BuildContext context) => AppShell(
    title: 'Paiement',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final text = Theme.of(context).textTheme;
      final total = _cart.total;
      final cash = _method == PaymentMethod.cash;
      // Champ vide : le client donne le compte exact.
      final change = (_amountReceived ?? total) - total;
      final ready = _cart.itemCount > 0 && !_cart.discountTooHigh && !_saving;
      return MobileColumn(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const OverlineLabel('TOTAL À ENCAISSER'),
                const SizedBox(height: 12),
                BigAmount(total),
              ],
            ),
          ),
          gap,
          Text('Comment le client paie-t-il ?', style: text.titleLarge),
          gap,
          for (final method in const [
            PaymentMethod.cash,
            PaymentMethod.orangeMoney,
            PaymentMethod.moovMoney,
          ]) ...[
            ChoiceButton(
              label: method.label,
              showRadio: true,
              selected: _method == method,
              onSelected: () => setState(() {
                _selected = method;
                _amountReceived = null;
                _received.clear();
              }),
            ),
            gap,
          ],
          if (cash) ...[
            _receivedField(total, change),
            gap,
            Row(
              children: [
                Expanded(
                  child: Text('Monnaie à rendre', style: text.bodyLarge),
                ),
                Text(
                  formatFcfa(change < 0 ? 0 : change),
                  style: text.titleLarge?.copyWith(color: AppColors.primary),
                ),
              ],
            ),
            gap,
          ],
          FilledButton(
            onPressed: ready && (!cash || change >= 0) ? _confirm : null,
            child: const Text('Confirmer le paiement'),
          ),
          gap,
          OutlinedButton(
            onPressed: ready
                ? () => Get.toNamed<void>(AppRoutes.creditClient)
                : null,
            child: const Text('Vente à crédit'),
          ),
        ],
      );
    }),
  );

  Future<void> _confirm() async {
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
    if (sale == null) {
      setState(() => _saving = false);
      return;
    }
    // Le panier est vidé : on ne doit pas pouvoir revenir au paiement.
    Get.offAllNamed<void>(AppRoutes.saleConfirmation, arguments: sale);
  }
}
