import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';
import '../widgets/debt_widgets.dart';

class RepaymentConfirmationView extends StatefulWidget {
  const RepaymentConfirmationView({super.key});

  @override
  State<RepaymentConfirmationView> createState() =>
      _RepaymentConfirmationViewState();
}

class _RepaymentConfirmationViewState extends State<RepaymentConfirmationView> {
  final _controller = Get.find<ClientsController>();
  final _entry = Get.arguments is ClientTransaction
      ? Get.arguments as ClientTransaction
      : null;

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Solde actualisé',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final entry = _entry;
      final client = _controller.clientById(entry?.clientId);
      if (entry == null || client == null) {
        return const Center(child: Text('Remboursement introuvable.'));
      }
      final debt = _controller.debtOf(client);
      return MobileColumn(
        children: [
          DebtSummary(debt: debt),
          gap,
          AppNotice(
            title: 'Remboursement enregistré',
            message:
                '${formatFcfa(entry.amount)} reçus · sauvegardés sur cet appareil.',
            kind: AppNoticeKind.success,
          ),
          gap,
          FilledButton(
            onPressed: () => Get.offAllNamed<void>(AppRoutes.debts),
            child: const Text('Voir le carnet actualisé'),
          ),
          if (debt.balance > 0) ...[
            gap,
            OutlinedButton(
              onPressed: () => copyReminder(debt),
              child: const Text('Envoyer un rappel WhatsApp'),
            ),
          ],
          gap,
          DebtHistory(entries: _controller.transactionsFor(client.id)),
          OutlinedButton(
            onPressed: () => _shareReceipt(entry, debt),
            child: const Text('Partager le reçu'),
          ),
        ],
      );
    }),
  );

  Future<void> _shareReceipt(ClientTransaction entry, Debt debt) async {
    await Clipboard.setData(
      ClipboardData(
        text: [
          Get.find<RemoteDataController>().activeMerchantName.value,
          'Reçu de remboursement',
          formatReceiptDate(entry.date),
          'Client : ${debt.client.name}',
          'Montant reçu : ${formatFcfa(entry.amount)}',
          'Paiement : ${entry.method}',
          if (entry.note.isNotEmpty) 'Note : ${entry.note}',
          'Solde restant : ${formatFcfa(debt.balance)}',
        ].join('\n'),
      ),
    );
    Get.snackbar('Reçu copié', 'Collez-le dans WhatsApp ou un message.');
  }
}
