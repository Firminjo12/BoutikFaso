import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../expenses/controllers/expenses_controller.dart';
import '../../notifications/controllers/notifications_controller.dart';

class MenuView extends StatelessWidget {
  const MenuView({super.key});

  @override
  Widget build(BuildContext context) {
    final remote = Get.find<RemoteDataController>();
    return AppShell(
      title: 'Menu',
      child: Obx(() {
        final clients = Get.find<ClientsController>();
        final expenses = Get.find<ExpensesController>();
        final sync = Get.find<OfflineSyncService>();
        final notifications = Get.find<NotificationsController>();
        final debts = clients.totalOutstanding;
        final pending = sync.pendingCount.value;
        final unread = notifications.unreadCount;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Votre boutique, en un geste.',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Tous les outils de gestion au même endroit.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            _StoreBanner(remote: remote),
            const SizedBox(height: 18),
            _MenuTile(
              icon: Icons.people_outline,
              title: 'Clients',
              subtitle:
                  '${clients.clients.length} client(s) · ${formatFcfa(debts)} de dettes',
              route: AppRoutes.clients,
            ),
            _MenuTile(
              icon: Icons.inventory_2_outlined,
              title: 'Produits',
              subtitle: 'Catalogue, prix et catégories',
              route: AppRoutes.products,
            ),
            _MenuTile(
              icon: Icons.receipt_long_outlined,
              title: 'Dépenses',
              subtitle:
                  'Suivre les sorties de caisse · ${formatFcfa(expenses.todayTotal)} aujourd’hui',
              route: AppRoutes.expenses,
            ),
            _MenuTile(
              icon: Icons.bar_chart_outlined,
              title: 'Rapports',
              subtitle: 'Lire les chiffres de votre boutique',
              route: AppRoutes.reports,
            ),
            _MenuTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: unread > 0
                  ? '$unread alerte(s) à consulter'
                  : 'Alertes de stock, dettes et synchronisation',
              route: AppRoutes.notifications,
              badge: unread > 0 ? '$unread' : null,
            ),
            _MenuTile(
              icon: Icons.cloud_sync_outlined,
              title: 'Synchronisation',
              subtitle: pending > 0
                  ? '$pending opération(s) en attente'
                  : 'État de connexion et opérations',
              route: AppRoutes.sync,
              badge: pending > 0 ? '$pending' : null,
            ),
            _MenuTile(
              icon: Icons.settings_outlined,
              title: 'Paramètres',
              subtitle: 'Boutique, compte et préférences',
              route: AppRoutes.settings,
            ),
          ],
        );
      }),
    );
  }
}

class _StoreBanner extends StatelessWidget {
  const _StoreBanner({required this.remote});

  final RemoteDataController remote;

  @override
  Widget build(BuildContext context) {
    final address = remote.activeMerchantAddress.value;
    final owner = remote.activeUserName.value;
    final subtitle = [
      if (owner.isNotEmpty) owner,
      if (address.isNotEmpty) address,
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    remote.activeMerchantName.value.isEmpty
                        ? 'Boutique'
                        : remote.activeMerchantName.value,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle.isEmpty
                        ? 'Votre boutique sur cet appareil'
                        : subtitle,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 21),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(subtitle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
        onTap: () => Get.toNamed<void>(route),
      ),
    );
  }
}
