import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';
import '../widgets/debt_widgets.dart';

class DebtDetailView extends StatefulWidget {
  const DebtDetailView({super.key});

  @override
  State<DebtDetailView> createState() => _DebtDetailViewState();
}

class _DebtDetailViewState extends State<DebtDetailView> {
  final _controller = Get.find<ClientsController>();
  final _clientId = Get.arguments?.toString() ?? '';

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Détail de la dette',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final client = _controller.clientById(_clientId);
      if (client == null) {
        return const Center(child: Text('Client introuvable.'));
      }
      final debt = _controller.debtOf(client);
      return MobileColumn(
        children: [
          DebtSummary(debt: debt, highlight: debt.status == DebtStatus.overdue),
          gap,
          if (debt.balance > 0) ...[
            FilledButton(
              onPressed: () =>
                  Get.toNamed<void>(AppRoutes.repayment, arguments: client.id),
              child: const Text('Enregistrer un remboursement'),
            ),
            gap,
            OutlinedButton(
              onPressed: () => copyReminder(debt),
              child: const Text('Envoyer un rappel WhatsApp'),
            ),
            gap,
          ],
          DebtHistory(entries: _controller.transactionsFor(client.id)),
        ],
      );
    }),
  );
}
