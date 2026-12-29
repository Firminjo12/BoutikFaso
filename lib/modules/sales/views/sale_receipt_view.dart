import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/sales_controller.dart';
import '../models/sale.dart';

class SaleReceiptView extends StatelessWidget {
  const SaleReceiptView({super.key});

  @override
  Widget build(BuildContext context) {
    final arguments = Get.arguments;
    return AppShell(
      title: 'Reçu de vente',
      child: arguments is! Sale
          ? const Center(child: Text('Reçu introuvable.'))
          : Obx(() {
              final controller = Get.find<SalesController>();
              final sale = arguments.copyWith(
                voided: controller.isVoided(arguments),
              );
              return MobileColumn(
                children: [
                  _Receipt(sale: sale),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => shareReceipt(sale),
                    child: const Text('Partager le reçu'),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => Get.offAllNamed<void>(AppRoutes.sales),
                    child: const Text('Nouvelle vente'),
                  ),
                  if (controller.canVoid(sale)) ...[
                    const SizedBox(height: 16),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      onPressed: () =>
                          Get.dialog<void>(_VoidSaleDialog(sale: sale)),
                      child: const Text('Annuler la vente'),
                    ),
                  ],
                ],
              );
            }),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'BoutikFaso',
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(color: AppColors.primaryDark),
            ),
            const SizedBox(height: 12),
            Text(
              _merchantLines().join('\n'),
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(formatReceiptDate(sale.date), style: text.bodySmall),
            const SizedBox(height: 12),
            Text('Reçu #${sale.receiptNumber}', style: text.titleLarge),
            const SizedBox(height: 12),
            if (sale.voided) ...[
              Text(
                'VENTE ANNULÉE',
                style: text.titleMedium?.copyWith(color: AppColors.error),
              ),
              const SizedBox(height: 12),
            ],
            for (final line in sale.lines)
              InfoTile(
                icon: Icons.inventory_2_outlined,
                title: line.productName,
                subtitle: _quantity(line),
                trailing: formatFcfa(line.total),
              ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'TOTAL : ${formatFcfa(sale.total)}',
                style: text.headlineSmall?.copyWith(
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(_paymentLines(sale).join('\n'), style: text.bodyMedium),
            if (sale.pending) ...[
              const SizedBox(height: 12),
              const Text(
                'Enregistré sur cet appareil.\nSynchronisation en attente.',
                style: TextStyle(
                  color: AppColors.warningText,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
            if (!sale.voided) ...[
              const SizedBox(height: 12),
              Text(
                'Merci pour votre confiance !',
                textAlign: TextAlign.center,
                style: text.titleSmall?.copyWith(color: AppColors.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VoidSaleDialog extends StatefulWidget {
  const _VoidSaleDialog({required this.sale});

  final Sale sale;

  @override
  State<_VoidSaleDialog> createState() => _VoidSaleDialogState();
}

class _VoidSaleDialogState extends State<_VoidSaleDialog> {
  bool _sending = false;
  String? _error;

  Future<void> _void() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await Get.find<SalesController>().voidSale(widget.sale);
    if (!mounted) return;
    if (error == null) return Navigator.of(context).pop();
    setState(() {
      _sending = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    return MockupDialog(
      children: [
        Text(
          'Annuler la vente #${sale.receiptNumber} ?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        Text(
          'Les articles reviennent en stock. '
          '${sale.paymentMethod == PaymentMethod.credit ? 'La dette du client est retirée.' : 'Pensez à rendre ${formatFcfa(sale.total)} au client.'} '
          'La vente reste visible, marquée « Annulée ». '
          'Cette action est définitive.',
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 16),
          AppNotice(
            title: 'Vente non annulée',
            message: error,
            kind: AppNoticeKind.error,
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _sending ? null : _void,
          child: Text(_sending ? 'Annulation…' : 'Annuler la vente'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Garder la vente'),
        ),
      ],
    );
  }
}

String _quantity(SaleLine line) =>
    '${line.quantity} × ${formatFcfa(line.unitPrice)}';

/// Boutique, puis ville et téléphone quand ils sont connus.
List<String> _merchantLines() {
  final remote = Get.find<RemoteDataController>();
  final contact = [
    remote.activeMerchantAddress.value,
    // Espaces insécables : le numéro ne se coupe pas en fin de ligne.
    remote.activeUserPhone.value.replaceAll(' ', '\u00A0'),
  ].where((value) => value.isNotEmpty).join(' · ');
  return [
    remote.activeMerchantName.value,
    contact,
  ].where((value) => value.isNotEmpty).toList();
}

List<String> _paymentLines(Sale sale) {
  final dueDate = sale.dueDate;
  return [
    if (sale.discount > 0) 'Remise : ${formatFcfa(sale.discount)}',
    if (sale.amountReceived != null) ...[
      'Espèces reçues : ${formatFcfa(sale.amountReceived!)}',
      'Monnaie rendue : ${formatFcfa(sale.changeDue!)}',
    ] else
      'Paiement : ${sale.paymentMethod.label}',
    if (sale.clientName != null) 'Client : ${sale.clientName}',
    if (dueDate != null) 'Échéance prévue : ${formatDate(dueDate)}',
    if (sale.note.isNotEmpty) 'Note : ${sale.note}',
  ];
}

/// Copie le reçu en texte, prêt à coller dans une messagerie.
Future<void> shareReceipt(Sale sale) async {
  await Clipboard.setData(
    ClipboardData(
      text: [
        ..._merchantLines(),
        'Reçu #${sale.receiptNumber}',
        if (sale.voided) 'VENTE ANNULÉE',
        formatReceiptDate(sale.date),
        for (final line in sale.lines)
          '${line.productName} · ${_quantity(line)} : ${formatFcfa(line.total)}',
        'TOTAL : ${formatFcfa(sale.total)}',
        ..._paymentLines(sale),
      ].join('\n'),
    ),
  );
  Get.snackbar('Reçu copié', 'Collez-le dans WhatsApp ou un message.');
}
