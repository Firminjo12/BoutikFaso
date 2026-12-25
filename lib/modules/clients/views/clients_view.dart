import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../../core/widgets/paged_table.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';
import '../widgets/debt_dialogs.dart';
import 'client_form_view.dart';

class ClientsView extends GetView<ClientsController> {
  const ClientsView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Clients',
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(
        () =>
            constraints.maxWidth >= 820 ? _desktop(context) : _mobile(context),
      ),
    ),
  );

  Widget _mobile(BuildContext context) {
    const gap = SizedBox(height: 16);
    final clients = controller.filteredClients;
    final purchase = controller.lastPurchase();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          sliver: SliverList.list(
            children: [
              LabeledField(
                label: 'Rechercher un client',
                child: _searchField(),
              ),
              gap,
              Row(
                children: [
                  Expanded(child: _countCard()),
                  const SizedBox(width: 12),
                  Expanded(child: _creditCard()),
                ],
              ),
              gap,
              const FilledButton(
                onPressed: _addClient,
                child: Text('Ajouter un client'),
              ),
              gap,
              if (clients.isEmpty) _empty(context),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList.builder(
            itemCount: clients.length,
            itemBuilder: (context, index) {
              final client = clients[index];
              return InfoTile(
                icon: Icons.people_outline,
                title: client.name,
                subtitle:
                    '${client.phone} · Achats : ${formatFcfa(client.totalPurchases)}',
                trailing: formatFcfa(client.outstandingBalance),
                onTap: () => Get.toNamed<void>(
                  AppRoutes.debtDetail,
                  arguments: client.id,
                ),
              );
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          sliver: SliverList.list(
            children: [
              Text(
                'Dernier achat client',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              gap,
              if (purchase == null)
                Text(
                  'Aucun achat enregistré pour le moment.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                InfoTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: _nameOf(purchase),
                  subtitle: [
                    formatShortDate(purchase.date),
                    ?purchase.saleReference,
                  ].join(' · '),
                  trailing: formatFcfa(purchase.amount),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Aucune maquette ordinateur n’existe pour les clients : mêmes indicateurs
  /// que sur mobile, dans la mise en page de la maquette « Dettes ».
  Widget _desktop(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final clients = controller.filteredClients;
    final purchase = controller.lastPurchase();
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gardez le contact.', style: text.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Retrouvez les achats et coordonnées de vos clients.',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            const SizedBox(
              width: 215,
              child: FilledButton(
                onPressed: _addClient,
                child: Text('Ajouter un client'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _countCard(desktop: true)),
            const SizedBox(width: 24),
            Expanded(child: _creditCard(desktop: true)),
            const SizedBox(width: 24),
            Expanded(
              child: _card(
                'Dernier achat client',
                purchase == null ? '—' : formatFcfa(purchase.amount),
                purchase == null
                    ? 'Aucun achat enregistré'
                    : '${_nameOf(purchase)} · ${formatShortDate(purchase.date)}',
                desktop: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: 390, child: _searchField()),
                ),
                const SizedBox(height: 18),
                if (clients.isEmpty) _empty(context) else _table(clients),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _table(List<Client> clients) => PagedTable<Client>(
    items: clients,
    noun: 'client',
    onTap: (client) => showDebtDetail(client.id),
    columns: const [
      ('Client', 230),
      ('Téléphone', 170),
      ('Quartier', 170),
      ('Achats', 140),
      ('Solde dû', 140),
      ('Dernier achat', 130),
      ('Actions', 100),
    ],
    cells: (client) {
      final purchase = controller.lastPurchase(client.id);
      return [
        TableText(client.name, weight: FontWeight.w600),
        TableText(client.phone),
        TableText(client.address.isEmpty ? '—' : client.address),
        TableText(formatFcfa(client.totalPurchases)),
        TableText(formatFcfa(client.outstandingBalance)),
        TableText(purchase == null ? '—' : formatDate(purchase.date)),
        InkWell(
          onTap: () => openClientForm(client: client),
          child: const TableText(
            'Modifier',
            color: AppColors.primary,
            weight: FontWeight.w600,
          ),
        ),
      ];
    },
  );

  Widget _card(
    String label,
    String value,
    String note, {
    required bool desktop,
  }) => StatCard(
    label: label,
    value: value,
    note: note,
    height: desktop ? 113 : 132,
    padding: desktop ? 16 : 12,
    labelSize: desktop ? 14 : 12,
  );

  Widget _countCard({bool desktop = false}) => _card(
    'Clients',
    formatNumber(controller.clients.length),
    'Clients enregistrés',
    desktop: desktop,
  );

  Widget _creditCard({bool desktop = false}) => _card(
    'À crédit',
    formatCount(controller.clientsWithDebt, 'client'),
    '${formatFcfa(controller.totalOutstanding)} dus',
    desktop: desktop,
  );

  Widget _searchField() => TextFormField(
    // La recherche survit à un changement d’écran : l’afficher.
    initialValue: controller.searchQuery.value,
    onChanged: (value) => controller.searchQuery.value = value,
    decoration: const InputDecoration(
      hintText: 'Nom ou téléphone',
      prefixIcon: Icon(Icons.search),
      prefixIconConstraints: BoxConstraints(minWidth: 50),
    ),
  );

  Widget _empty(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      controller.clients.isEmpty
          ? 'Aucun client enregistré.'
          : 'Aucun client trouvé.',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  );

  String _nameOf(ClientTransaction item) =>
      controller.clientById(item.clientId)?.name ?? 'Client';
}

Future<void> _addClient() async {
  final client = await openClientForm();
  if (client == null) return;
  Get.snackbar('Client enregistré', '${client.name} est dans votre carnet.');
}
