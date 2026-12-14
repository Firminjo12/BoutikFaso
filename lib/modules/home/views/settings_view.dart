import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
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
        final accountSubtitle = [owner, phone]
            .where((part) => part.isNotEmpty)
            .join(' · ');
        final pending = sync.pendingCount.value;
        final lastSyncAt = sync.lastSyncAt.value;
        final error = sync.lastError.value;
        final syncSubtitle = error.isNotEmpty
            ? 'En attente du réseau'
            : pending > 0
            ? '$pending opération${pending > 1 ? 's' : ''} en attente'
            : lastSyncAt == null
            ? 'Pas encore synchronisé'
            : 'Dernière confirmation ${formatDateTime(lastSyncAt)}';

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            merchant.isEmpty ? 'Ma boutique' : merchant,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [owner, role].where((part) => part.isNotEmpty).join(' · '),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (address.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              address,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _SettingsTile(
              icon: Icons.storefront_outlined,
              title: 'Gérer ma boutique',
              subtitle: 'Nom, adresse et informations de la boutique',
              onTap: () => _comingSoon(
                'Gérer ma boutique',
                'La modification de la boutique sera branchée avec l’API.',
              ),
            ),
            _SettingsTile(
              icon: Icons.person_outline,
              title: 'Mon compte',
              subtitle: accountSubtitle.isEmpty
                  ? 'Profil et déconnexion'
                  : accountSubtitle,
              onTap: () => _showAccount(context, owner, phone, role),
            ),
            _SettingsTile(
              icon: Icons.tune_outlined,
              title: 'Préférences',
              subtitle: 'Français · FCFA',
              onTap: () => _comingSoon(
                'Préférences',
                'Langue : Français. Devise : FCFA. D’autres réglages arrivent bientôt.',
              ),
            ),
            _SettingsTile(
              icon: Icons.cloud_sync_outlined,
              title: 'Synchronisation',
              subtitle: syncSubtitle,
              onTap: () => Get.toNamed<void>(AppRoutes.sync),
            ),
            _SettingsTile(
              icon: Icons.shield_outlined,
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
            _AccountRow(
              label: 'Téléphone',
              value: phone.isEmpty ? '—' : phone,
            ),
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

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
        trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: onTap,
      ),
    );
  }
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
