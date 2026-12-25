import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../widgets/operation_tile.dart';

enum _SyncState { sending, failed, offline, waiting, upToDate, never }

class SyncView extends StatelessWidget {
  const SyncView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Synchronisation',
    child: Obx(() {
      const gap = SizedBox(height: 16);
      final text = Theme.of(context).textTheme;
      final sync = Get.find<OfflineSyncService>();
      final pending = sync.pendingCount.value;
      final lastSyncAt = sync.lastSyncAt.value;
      final state = _state(sync);
      final done = state == _SyncState.upToDate;
      final operations = done
          ? sync.confirmedOperations.toList()
          : sync.pendingOperations.toList();
      return MobileColumn(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Icon(Icons.sync, color: AppColors.primary),
          ),
          gap,
          Text(switch (state) {
            _SyncState.sending => 'Envoi en cours…',
            _SyncState.failed => 'Réessayons ensemble.',
            _SyncState.upToDate => 'Tout est à jour.',
            _ => 'Votre boutique reste active.',
          }, style: text.headlineSmall?.copyWith(color: AppColors.primaryDark)),
          gap,
          _notice(sync, state),
          gap,
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatCount(pending, 'opération')} en attente',
                    style: text.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Dernière synchronisation réussie',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    lastSyncAt == null
                        ? 'Pas encore synchronisé'
                        : formatDateTime(lastSyncAt),
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    done
                        ? 'Votre travail est sauvegardé et synchronisé.'
                        : 'Gardez cet appareil : les données non envoyées y '
                              'sont conservées.',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          gap,
          if (operations.isNotEmpty) ...[
            Text(
              done ? 'Opérations confirmées' : 'À synchroniser',
              style: text.titleLarge,
            ),
            gap,
            OperationList(operations, confirmed: done),
          ],
          ..._actions(sync, state),
          if (done && ApiClient.localOnlyMode) ...[
            gap,
            Text(
              'Démonstration : le retour Internet est simulé par une action. '
              'Aucune donnée réelle n’est transmise.',
              style: text.bodySmall,
            ),
          ],
        ],
      );
    }),
  );

  _SyncState _state(OfflineSyncService sync) {
    if (sync.syncing.value) return _SyncState.sending;
    if (sync.lastError.value.isNotEmpty || sync.conflicts.value > 0) {
      return _SyncState.failed;
    }
    if (sync.offline.value) return _SyncState.offline;
    if (sync.pendingCount.value > 0) return _SyncState.waiting;
    return sync.lastSyncAt.value == null
        ? _SyncState.never
        : _SyncState.upToDate;
  }

  Widget _notice(OfflineSyncService sync, _SyncState state) {
    final confirmed = sync.confirmedOperations.length;
    final plural = confirmed > 1 ? 's' : '';
    return switch (state) {
      _SyncState.sending => const AppNotice(
        kind: AppNoticeKind.success,
        title: 'En ligne · Synchronisation en cours',
        message: 'Connexion rétablie · attente de confirmation.',
      ),
      _SyncState.failed => AppNotice(
        kind: AppNoticeKind.error,
        title: 'Erreur de synchronisation',
        message: sync.lastError.value.isNotEmpty
            ? sync.lastError.value
            : 'Le serveur a refusé ${formatCount(sync.conflicts.value, 'opération')}. Rien n’est perdu.',
      ),
      _SyncState.offline => const AppNotice(
        title: 'Mode hors ligne actif',
        message: 'Les opérations restent sur cet appareil.',
      ),
      _SyncState.upToDate => AppNotice(
        kind: AppNoticeKind.success,
        title: 'En ligne · Synchronisation réussie',
        message: confirmed == 0
            ? 'Aucune opération à envoyer.'
            : '${formatCount(confirmed, 'opération')} confirmée$plural par le serveur.',
      ),
      _ => const AppNotice(
        title: 'En attente de synchronisation',
        message: 'Les opérations restent sur cet appareil.',
      ),
    };
  }

  List<Widget> _actions(OfflineSyncService sync, _SyncState state) =>
      switch (state) {
        _SyncState.sending => [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              disabledForegroundColor: AppColors.primary,
              side: BorderSide.none,
            ),
            onPressed: null,
            child: const Text('Attente du serveur…'),
          ),
          if (ApiClient.localOnlyMode) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: sync.simulateNetworkError,
              child: const Text('Simuler une erreur réseau'),
            ),
          ],
        ],
        _SyncState.upToDate => [
          FilledButton(
            onPressed: () => Get.offAllNamed<void>(AppRoutes.home),
            child: const Text('Retour à l’accueil'),
          ),
        ],
        _ => [
          FilledButton(
            onPressed: () => _synchronize(sync),
            child: Text(switch (state) {
              _SyncState.failed => 'Réessayer',
              _SyncState.offline => 'Retour Internet · Synchroniser',
              _ => 'Synchroniser maintenant',
            }),
          ),
        ],
      };

  Future<void> _synchronize(OfflineSyncService sync) async {
    await sync.synchronize();
    if (ApiClient.localOnlyMode || !sync.offline.value) return;
    Get.snackbar(
      'Toujours hors ligne',
      'Vérifiez la connexion Internet. Vos opérations sont conservées.',
    );
  }
}
