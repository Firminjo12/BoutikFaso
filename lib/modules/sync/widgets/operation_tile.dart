import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';

const _icon = Icons.inventory_2_outlined;

/// Opération de la file locale, par exemple « Vente #BF-0249 ».
class OperationTile extends StatelessWidget {
  const OperationTile(this.operation, {this.confirmed = false, super.key});

  final Map<String, dynamic> operation;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final payload =
        (operation['payload'] as Map?)?.cast<String, dynamic>() ?? const {};
    final amount = num.tryParse(
      '${payload['local_total'] ?? payload['amount']}',
    );
    final receipt = payload['local_receipt_number'];
    final message = operation['message'];
    return InfoTile(
      icon: _icon,
      title: receipt == null ? _title : 'Vente #$receipt',
      subtitle:
          message?.toString() ??
          (confirmed
              ? 'Confirmée par le serveur'
              : 'Enregistrée sur cet appareil'),
      trailing: amount == null ? '' : formatFcfa(amount),
      onTap: message == null || confirmed ? null : () => _confirmDiscard(),
    );
  }

  /// Une opération refusée se renvoie avec « Réessayer », ou s’abandonne ici.
  Future<void> _confirmDiscard() => Get.dialog<void>(
    MockupDialog(
      children: [
        AppNotice(
          title: 'Refusée par le serveur',
          message: operation['message'].toString(),
          kind: AppNoticeKind.error,
        ),
        const SizedBox(height: 16),
        const Text(
          'Si vous l’abandonnez, elle ne sera jamais envoyée au serveur et '
          'disparaîtra de cet appareil.',
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () {
            Get.back<void>();
            Get.find<OfflineSyncService>().discard(
              operation['operation_id'].toString(),
            );
          },
          child: const Text('L’abandonner'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Get.back<void>(),
          child: const Text('La garder'),
        ),
      ],
    ),
  );

  String get _title => switch (operation['operation_type']) {
    'sale.create' => 'Vente',
    'client.create' => 'Nouveau client',
    'client.update' => 'Client modifié',
    'client.delete' => 'Client supprimé',
    'credit.repayment' => 'Remboursement',
    'expense.create' => 'Dépense',
    'expense.delete' => 'Dépense supprimée',
    'stock.movement' => 'Mouvement de stock',
    'product.create' => 'Nouveau produit',
    'product.update' => 'Produit modifié',
    'product.delete' => 'Produit supprimé',
    'category.create' => 'Nouvelle catégorie',
    'category.delete' => 'Catégorie supprimée',
    _ => 'Opération locale',
  };
}

/// Liste des maquettes : la dernière vente, puis les opérations précédentes
/// regroupées. Les opérations bloquées restent visibles une à une.
class OperationList extends StatefulWidget {
  const OperationList(this.operations, {this.confirmed = false, super.key});

  /// De la plus ancienne à la plus récente.
  final List<Map<String, dynamic>> operations;
  final bool confirmed;

  @override
  State<OperationList> createState() => _OperationListState();
}

class _OperationListState extends State<OperationList> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final blocked = widget.operations
        .where((item) => item['message'] != null)
        .toList();
    final others = widget.operations.reversed
        .where((item) => item['message'] == null)
        .toList();
    final lastSale = others.firstOrNull?['operation_type'] == 'sale.create'
        ? others.removeAt(0)
        : null;
    final plural = others.length > 1 ? 's' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in blocked) OperationTile(item),
        if (lastSale != null)
          OperationTile(lastSale, confirmed: widget.confirmed),
        if (others.isNotEmpty)
          InfoTile(
            icon: _icon,
            title:
                '${formatCount(others.length, 'opération')} précédente$plural',
            subtitle: widget.confirmed
                ? 'Confirmée$plural par le serveur'
                : _kinds(others),
            trailing: formatCount(others.length, 'élément'),
            onTap: () => setState(() => _expanded = !_expanded),
          ),
        if (_expanded)
          for (final item in others)
            OperationTile(item, confirmed: widget.confirmed),
      ],
    );
  }

  /// Par exemple « Vente · stock · remboursement ».
  String _kinds(List<Map<String, dynamic>> operations) {
    final kinds = {
      for (final item in operations.reversed)
        switch (item['operation_type'].toString().split('.').first) {
          'sale' => 'vente',
          'stock' => 'stock',
          'credit' => 'remboursement',
          'client' => 'client',
          'expense' => 'dépense',
          'product' => 'produit',
          'category' => 'catégorie',
          _ => 'autre',
        },
    }.join(' · ');
    return kinds[0].toUpperCase() + kinds.substring(1);
  }
}
