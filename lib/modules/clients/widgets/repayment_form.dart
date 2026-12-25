import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../sales/models/sale.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';

/// Saisie d’un remboursement, partagée par l’écran mobile et la fenêtre
/// ordinateur.
class RepaymentForm extends StatefulWidget {
  const RepaymentForm({
    required this.onSaved,
    this.clientId,
    this.onCancel,
    super.key,
  });

  /// Sans client, le formulaire demande de le choisir.
  final String? clientId;
  final ValueChanged<ClientTransaction> onSaved;

  /// Présent dans la fenêtre ordinateur uniquement.
  final VoidCallback? onCancel;

  @override
  State<RepaymentForm> createState() => _RepaymentFormState();
}

class _RepaymentFormState extends State<RepaymentForm> {
  static const _methods = [
    PaymentMethod.cash,
    PaymentMethod.orangeMoney,
    PaymentMethod.moovMoney,
  ];

  final _controller = Get.find<ClientsController>();
  final _amountField = TextEditingController();
  final _note = TextEditingController();
  late String? _clientId = widget.clientId;
  PaymentMethod _method = PaymentMethod.cash;
  DateTime _day = DateTime.now();
  int _amount = 0;

  @override
  void dispose() {
    _amountField.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialog = widget.onCancel != null;
    final gap = SizedBox(height: dialog ? 20 : 16);
    final text = Theme.of(context).textTheme;
    return Obx(() {
      final client = _controller.clientById(_clientId);
      final debt = client == null ? null : _controller.debtOf(client);
      final balance = client?.outstandingBalance ?? 0;
      final tooHigh = client != null && _amount > balance;
      final valid = client != null && _amount > 0 && !tooHigh;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (dialog)
            Text('Enregistrer un remboursement', style: text.headlineSmall)
          else
            Text(client?.name ?? 'Client introuvable', style: text.titleLarge),
          gap,
          if (widget.clientId == null) ...[
            LabeledField(
              label: 'Client',
              child: AppDropdown<String>(
                value: client?.id,
                hint: 'Choisir un client',
                items: [
                  for (final item in _controller.openDebts)
                    DropdownMenuItem(
                      value: item.client.id,
                      child: Text(
                        '${item.client.name} · ${formatFcfa(item.balance)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _clientId = value;
                  _day = DateTime.now();
                }),
              ),
            ),
            gap,
          ] else ...[
            Text(
              dialog
                  ? '${client?.name ?? 'Client introuvable'} · Solde : ${formatFcfa(balance)}'
                  : 'Solde à rembourser : ${formatFcfa(balance)}',
              style: text.bodyMedium,
            ),
            gap,
          ],
          LabeledField(
            label: dialog ? 'Montant reçu (FCFA)' : 'Montant remboursé (FCFA)',
            child: AmountField(
              controller: _amountField,
              errorText: tooHigh
                  ? 'Le solde dû est de ${formatFcfa(balance)}.'
                  : null,
              onChanged: (value) => setState(() => _amount = value ?? 0),
            ),
          ),
          gap,
          LabeledField(
            label: 'Mode de paiement',
            child: AppDropdown<PaymentMethod>(
              value: _method,
              items: [
                for (final method in _methods)
                  DropdownMenuItem(value: method, child: Text(method.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _method = value);
              },
            ),
          ),
          gap,
          LabeledField(
            label: dialog ? 'Date du paiement' : 'Date du remboursement',
            child: DateField(
              value: _day,
              firstDate: debt?.since ?? _day,
              lastDate: DateTime.now(),
              onChanged: (value) => setState(() => _day = value),
            ),
          ),
          gap,
          if (dialog)
            Text(
              client == null
                  ? 'Nouveau solde : —'
                  : 'Nouveau solde : ${formatFcfa(tooHigh ? balance : balance - _amount)}',
              style: text.titleLarge?.copyWith(color: AppColors.primary),
            )
          else ...[
            LabeledField(
              label: 'Note (facultatif)',
              child: TextField(
                controller: _note,
                minLines: 3,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Paiement à la boutique',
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
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tooHigh
                            ? 'Solde : ${formatFcfa(balance)}'
                            : '${formatNumber(balance)} − ${formatNumber(_amount)} = ${formatFcfa(balance - _amount)}',
                        style: text.titleLarge?.copyWith(
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Un reçu de remboursement sera disponible.',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
          gap,
          FilledButton(
            onPressed: valid ? () => _save(client.id) : null,
            child: const Text('Enregistrer le remboursement'),
          ),
          if (dialog) ...[
            gap,
            OutlinedButton(
              onPressed: widget.onCancel,
              child: const Text('Annuler'),
            ),
          ],
        ],
      );
    });
  }

  void _save(String clientId) {
    final entry = _controller.recordRepayment(
      clientId: clientId,
      amount: _amount,
      method: _method.label,
      note: _note.text,
      day: _day,
    );
    if (entry != null) widget.onSaved(entry);
  }
}
