import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../widgets/repayment_form.dart';

class RepaymentView extends StatefulWidget {
  const RepaymentView({super.key});

  @override
  State<RepaymentView> createState() => _RepaymentViewState();
}

class _RepaymentViewState extends State<RepaymentView> {
  final _clientId = Get.arguments?.toString() ?? '';

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Remboursement',
    child: MobileColumn(
      children: [
        RepaymentForm(
          clientId: _clientId,
          onSaved: (entry) => Get.offNamed<void>(
            AppRoutes.repaymentConfirmation,
            arguments: entry,
          ),
        ),
      ],
    ),
  );
}
