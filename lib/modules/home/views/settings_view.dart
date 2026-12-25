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
import '../../cashier/controllers/cart_controller.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final remote = Get.find<RemoteDataController>();
    final sync = Get.find<OfflineSyncService>();
    return AppShell(
      title: 'Paramètres',
      child: Obx(() {
        final merchant = remote.activeMerchantName.value;
        final owner = remote.activeUserName.value;
        final phone = remote.activeUserPhone.value;
        final address = remote.activeMerchantAddress.value;
        final role = _roleLabel(remote.activeRole.value);
        final pending = sync.pendingCount.value;
        final lastSyncAt = sync.lastSyncAt.value;
        final error = sync.lastError.value;
        final syncSubtitle = error.isNotEmpty
            ? 'Erreur de synchronisation'
            : sync.offline.value
            ? 'Hors ligne · ${formatNumber(pending)} en attente'
            : pending > 0
            ? '$pending opération${pending > 1 ? 's' : ''} en attente'
            : lastSyncAt == null
            ? 'Pas encore synchronisé'
            : 'Dernière confirmation ${formatDateTime(lastSyncAt)}';

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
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
              onTap: () => _comingSoon(
                'Gérer ma boutique',
                'La modification de la boutique sera branchée avec l’API.',
              ),
            ),
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Mon compte',
              subtitle: 'Gérer mon compte',
              onTap: () => _showAccount(context, owner, phone, role),
            ),
            LinkCard(
              icon: Icons.settings_outlined,
              title: 'Préférences',
              subtitle: 'Français · FCFA',
              onTap: () => _comingSoon(
                'Préférences',
                'Langue : Français. Devise : FCFA. D’autres réglages arrivent bientôt.',
              ),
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
              subtitle: lastSyncAt == null
                  ? 'Les données restent sur cet appareil'
                  : 'Copie locale · dernière sync ${formatTime(lastSyncAt)}',
              onTap: () => Get.toNamed<void>(AppRoutes.sync),
            ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.remove_shopping_cart_outlined,
                      color: AppColors.muted,
                    ),
                    title: const Text('Vider le panier'),
                    subtitle: const Text(
                      'Supprime les articles en cours de vente.',
                    ),
                    onTap: () {
                      Get.find<CartController>().clear();
                      Get.snackbar(
                        'Panier vidé',
                        'Le panier en cours a été supprimé.',
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.error),
                    title: const Text(
                      'Se déconnecter',
                      style: TextStyle(color: AppColors.error),
                    ),
                    subtitle: const Text(
                      'Vous devrez vous reconnecter pour retrouver la boutique.',
                    ),
                    onTap: () => Get.find<AuthController>().logout(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Boutik Faso · Version de démonstration. '
              'Les données sont synchronisées avec le serveur et conservées '
              'sur cet appareil pour fonctionner hors ligne.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        );
      }),
    );
  }

  void _comingSoon(String title, String message) {
    Get.snackbar(title, message);
  }

  void _showAccount(
    BuildContext context,
    String name,
    String phone,
    String role,
  ) {
    Get.dialog<void>(
      AlertDialog(
        title: const Text('Mon compte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AccountRow(label: 'Nom', value: name.isEmpty ? '—' : name),
            _AccountRow(label: 'Téléphone', value: phone.isEmpty ? '—' : phone),
            _AccountRow(label: 'Rôle', value: role.isEmpty ? '—' : role),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<void>(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  String _roleLabel(String value) => switch (value) {
    'owner' => 'Administrateur',
    'manager' => 'Gérant',
    'cashier' => 'Caissier',
    'stock_manager' => 'Gestionnaire de stock',
    _ => '',
  };
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(label, style: const TextStyle(color: AppColors.muted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
