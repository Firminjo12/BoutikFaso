import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../models/sale.dart';

/// Confirmation ordinateur après une vente.
class SaleSavedDialog extends StatelessWidget {
  const SaleSavedDialog({required this.sale, super.key});

  final Sale sale;

  @override
  Widget build(BuildContext context) => MockupDialog(
    children: [
      const Align(
        alignment: Alignment.centerLeft,
        child: Icon(Icons.check, color: AppColors.primary),
      ),
      const SizedBox(height: 20),
      Text(
        'Vente enregistrée\navec succès',
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: AppColors.primaryDark),
      ),
      const SizedBox(height: 20),
      BigAmount(sale.total),
      const SizedBox(height: 20),
      Text(
        '${sale.summary}\nVente #${sale.receiptNumber}',
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 16,
          height: 1.4,
        ),
      ),
      if (sale.pending) ...[
        const SizedBox(height: 20),
        const AppNotice.savedLocally(),
      ],
      const SizedBox(height: 20),
      FilledButton(
        onPressed: Get.back<void>,
        child: const Text('Fermer et continuer'),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () {
          Get.back<void>();
          Get.toNamed<void>(AppRoutes.saleReceipt, arguments: sale);
        },
        child: const Text('Voir le reçu'),
      ),
    ],
  );
}
