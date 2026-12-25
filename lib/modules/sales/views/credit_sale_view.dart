import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../cashier/controllers/cart_controller.dart';
import '../../clients/controllers/clients_controller.dart';
import '../controllers/checkout_flow.dart';
import '../models/sale.dart';
import 'credit_client_selection_view.dart' show outstandingLabel;

class CreditSaleView extends StatefulWidget {
  const CreditSaleView({super.key});

  @override
  State<CreditSaleView> createState() => _CreditSaleViewState();
}

class _CreditSaleViewState extends State<CreditSaleView> {
  final _clientId = Get.arguments?.toString() ?? '';
  final _note = TextEditingController();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Vente à crédit',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final text = Theme.of(context).textTheme;
      final client = Get.find<ClientsController>().clientById(_clientId);
      final cart = Get.find<CartController>();
      if (client == null) {
        return const Center(child: Text('Client introuvable.'));
      }
      final lines = cart.lines;
      final today = DateTime.now();
      return MobileColumn(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(client.name, style: text.titleLarge),
                  const SizedBox(height: 12),
                  Text(client.phone, style: text.bodyMedium),
                  const SizedBox(height: 12),
                  Text(
                    outstandingLabel(client),
                    style: text.bodySmall?.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ),
          gap,
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BigAmount(cart.total),
                  const SizedBox(height: 12),
                  Text(
                    [
                      for (final line in lines)
                        '${line.product.name} : ${formatFcfa(line.total)}',
                      if (cart.discount.value > 0)
                        'Remise : ${formatFcfa(cart.discount.value)}',
                    ].join('\n'),
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          gap,
          LabeledField(
            label: 'Date de remboursement prévue',
            child: DateField(
              value: _dueDate,
              firstDate: today,
              lastDate: DateTime(today.year + 5),
              onChanged: (value) => setState(() => _dueDate = value),
            ),
          ),
          gap,
          LabeledField(
            label: 'Note (facultatif)',
            child: TextField(
              controller: _note,
              minLines: 3,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Règlement prévu samedi prochain',
              ),
            ),
          ),
          gap,
          const AppNotice(
            title: 'À confirmer avec le client',
            message: 'Aucun argent n’entre en caisse pour cette vente.',
          ),
          gap,
          FilledButton(
            onPressed: _saving || lines.isEmpty || cart.discountTooHigh
                ? null
                : _save,
            child: const Text('Confirmer le crédit'),
          ),
        ],
      );
    }),
  );

  Future<void> _save() async {
    setState(() => _saving = true);
    final sale = await recordSale(
      CheckoutPayment(
        method: PaymentMethod.credit,
        clientId: _clientId,
        dueDate: _dueDate,
        note: _note.text.trim(),
      ),
    );
    if (!mounted) return;
    if (sale == null) {
      setState(() => _saving = false);
      return;
    }
    Get.offAllNamed<void>(AppRoutes.saleConfirmation, arguments: sale);
  }
}
