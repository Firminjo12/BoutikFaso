import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../shop/controllers/shop_controller.dart';
import '../../shop/models/shop_application.dart';
import 'account_dialogs.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final remote = Get.find<RemoteDataController>();
    final sync = Get.find<OfflineSyncService>();
    final shop = Get.isRegistered<ShopController>()
        ? Get.find<ShopController>()
        : null;
    return AppShell(
      title: 'Paramètres',
      child: Obx(() {
        final merchant = remote.activeMerchantName.value;
        final owner = remote.activeUserName.value;
        final address = remote.activeMerchantAddress.value;
        final role = _roleLabel(remote.activeRole.value);
        final pending = sync.pendingCount.value;
        final lastSyncAt = sync.lastSyncAt.value;
        final error = sync.lastError.value;
        final savedAt = sync.lastLocalSaveAt.value;
        // Sans boutique, rien à présenter ni à gérer ici.
        final hasShop = shop?.status.value != ShopStatus.none;
        final syncSubtitle = error.isNotEmpty
            ? 'Erreur de synchronisation'
            : sync.offline.value
            ? 'Hors ligne · ${formatNumber(pending)} en attente'
            : pending > 0
            ? 'En ligne · ${formatCount(pending, 'opération')} en attente'
            : lastSyncAt == null
            ? 'En ligne · Pas encore synchronisé'
            : 'En ligne · Dernière confirmation ${_moment(lastSyncAt)}';

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            if (hasShop) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        merchant.isEmpty ? 'Ma boutique' : merchant,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: AppColors.primaryDark),
                      ),
                      if (owner.isNotEmpty || role.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          [
                            owner,
                            role,
                          ].where((part) => part.isNotEmpty).join(' · '),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      if (address.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          address,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LinkCard(
                icon: Icons.settings_outlined,
                title: 'Ma boutique',
                subtitle: 'Gérer ma boutique',
                onTap: shop == null || shop.status.value == null
                    ? openShopDialog
                    : () => Get.toNamed<void>(AppRoutes.myShop),
              ),
            ],
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Mon compte',
              subtitle: 'Gérer mon compte',
              onTap: openAccountDialog,
            ),
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Préférences',
              subtitle: 'Français · FCFA',
              onTap: openPreferencesDialog,
            ),
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Synchronisation',
              subtitle: syncSubtitle,
              onTap: () => Get.toNamed<void>(AppRoutes.sync),
            ),
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Sauvegarde',
              subtitle: savedAt == null
                  ? 'Aucune copie locale pour l’instant'
                  : 'Dernière copie locale : ${_moment(savedAt)}',
              onTap: () => Get.toNamed<void>(AppRoutes.sync),
            ),
            LinkCard(
              icon: Icons.logout,
              color: AppColors.error,
              titleColor: AppColors.error,
              title: 'Se déconnecter',
              subtitle: 'Vous devrez vous reconnecter.',
              onTap: () => Get.find<AuthController>().logout(),
            ),
          ],
        );
      }),
    );
  }

  /// Heure seule aujourd’hui, date et heure sinon.
  static String _moment(DateTime date) {
    final now = DateTime.now();
    final today =
        date.year == now.year && date.month == now.month && date.day == now.day;
    return today ? formatTime(date) : formatDateTime(date);
  }

  String _roleLabel(String value) => switch (value) {
    'owner' => 'Administrateur',
    'manager' => 'Gérant',
    'cashier' => 'Caissier',
    'stock_manager' => 'Gestionnaire de stock',
    _ => '',
  };
}
