import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../cashier/controllers/cart_controller.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../clients/models/client.dart';
import '../../clients/views/client_form_view.dart';

class CreditClientSelectionView extends GetView<ClientsController> {
  const CreditClientSelectionView({super.key});

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final text = Theme.of(context).textTheme;
    return AppShell(
      title: 'Choisir un client',
      child: Obx(() {
        final clients = controller.filteredClients;
        return MobileColumn(
          children: [
            Text('À qui accordez-vous ce crédit ?', style: text.headlineSmall),
            gap,
            Text(
              'Panier : ${formatFcfa(Get.find<CartController>().total)}',
              style: text.titleMedium?.copyWith(color: AppColors.primary),
            ),
            gap,
            LabeledField(
              label: 'Rechercher un client',
              child: TextFormField(
                initialValue: controller.searchQuery.value,
                onChanged: (value) => controller.searchQuery.value = value,
                decoration: const InputDecoration(
                  hintText: 'Nom ou téléphone',
                  prefixIcon: Icon(Icons.search),
                  prefixIconConstraints: BoxConstraints(minWidth: 50),
                ),
              ),
            ),
            gap,
            if (clients.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Aucun client trouvé.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
              ),
            for (final client in clients)
              InfoTile(
                icon: Icons.inventory_2_outlined,
                title: client.name,
                subtitle: outstandingLabel(client),
                trailing: 'Choisir',
                onTap: () => _choose(client.id),
              ),
            OutlinedButton(
              onPressed: _addClient,
              child: const Text('Ajouter un client'),
            ),
            gap,
            const AppNotice(
              title: 'Aucun paiement encaissé',
              message: 'Le montant sera ajouté au carnet de dettes.',
            ),
          ],
        );
      }),
    );
  }

  void _choose(String clientId) =>
      Get.toNamed<void>(AppRoutes.creditSale, arguments: clientId);

  Future<void> _addClient() async {
    final client = await openClientForm();
    if (client == null) return;
    final id = await controller.ensureRemoteClient(client.id);
    if (id != null) _choose(id);
  }
}

String outstandingLabel(Client client) => client.outstandingBalance > 0
    ? 'Dette en cours : ${formatFcfa(client.outstandingBalance)}'
    : 'Aucune dette en cours';
