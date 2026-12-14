import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';

class SyncView extends StatelessWidget {
  const SyncView({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<OfflineSyncService>();
    return AppShell(
      title: 'Synchronisation',
      child: Obx(() {
        final syncing = sync.syncing.value;
        final error = sync.lastError.value;
        final pending = sync.pendingCount.value;
        final blocked = sync.conflicts.value;
        final lastSyncAt = sync.lastSyncAt.value;

        final (statusIcon, statusColor, statusTitle, statusMessage) = syncing
            ? (
                Icons.sync_rounded,
                AppColors.primary,
                'Envoi en cours…',
                'Connexion rétablie, attente de confirmation du serveur.',
              )
            : error.isNotEmpty
            ? (
                Icons.cloud_off_outlined,
                AppColors.error,
                'Erreur de synchronisation',
                error,
              )
            : pending > 0
            ? (
                Icons.cloud_queue_outlined,
                AppColors.warning,
                '$pending opération${pending > 1 ? 's' : ''} en attente',
                'Vos données restent conservées sur cet appareil.',
              )
            : (
                Icons.cloud_done_outlined,
                AppColors.success,
                'Tout est à jour.',
                'Votre travail est sauvegardé et synchronisé.',
              );

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Center(
                        child: syncing
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: statusColor,
                                ),
                              )
                            : Icon(statusIcon, color: statusColor, size: 26),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusMessage,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dernière synchronisation réussie',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            lastSyncAt == null
                                ? 'Pas encore synchronisé'
                                : '${formatDate(lastSyncAt)} à ${formatTime(lastSyncAt)}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'À synchroniser',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '$pending opération${pending > 1 ? 's' : ''}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (sync.pendingOperations.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 20,
                  ),
                  child: Center(
                    child: Text(
                      'Aucune opération en attente sur cet appareil.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              for (final operation in sync.pendingOperations) ...[
                _PendingOperationCard(operation: operation),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: syncing ? null : sync.syncNow,
              icon: const Icon(Icons.sync),
              label: const Text('Synchroniser maintenant'),
            ),
            if (blocked > 0) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: sync.retryBlocked,
                icon: const Icon(Icons.replay_outlined),
                label: Text(
                  'Réessayer les $blocked opération${blocked > 1 ? 's' : ''} bloquée${blocked > 1 ? 's' : ''}',
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Les opérations non envoyées sont conservées sur cet appareil. '
              'La synchronisation reprend automatiquement au retour du réseau.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        );
      }),
    );
  }
}

class _PendingOperationCard extends StatelessWidget {
  const _PendingOperationCard({required this.operation});

  final Map<String, dynamic> operation;

  @override
  Widget build(BuildContext context) {
    final status = operation['status']?.toString() ?? 'pending';
    final blocked = status == 'conflict' || status == 'rejected';
    final payload = (operation['payload'] as Map?)?.cast<String, dynamic>();
    final amount = payload?['total_amount'] ?? payload?['amount'];
    final label = _operationLabel(operation['operation_type']?.toString() ?? '');
    final date = DateTime.tryParse(operation['occurred_at']?.toString() ?? '');
    return Card(
      child: ListTile(
        leading: Icon(
          blocked ? Icons.error_outline : Icons.upload_outlined,
          color: blocked ? AppColors.error : AppColors.primary,
        ),
        title: Text(label),
        subtitle: Text(
          [
            if (date != null) formatDateTime(date),
            if (blocked && operation['message'] != null)
              operation['message'].toString(),
            if (!blocked) 'Enregistrée sur cet appareil',
          ].join(' · '),
        ),
        trailing: amount == null
            ? _StatusChip(blocked: blocked, status: status)
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatFcfa(num.tryParse(amount.toString()) ?? 0),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 3),
                  _StatusChip(blocked: blocked, status: status),
                ],
              ),
      ),
    );
  }

  String _operationLabel(String type) => switch (type) {
    'sale.create' => 'Vente',
    'client.create' => 'Nouveau client',
    'client.update' => 'Client modifié',
    'credit.repayment' => 'Remboursement',
    'expense.create' => 'Dépense',
    'stock.movement' => 'Mouvement de stock',
    'product.create' => 'Nouveau produit',
    'product.update' => 'Produit modifié',
    'category.create' => 'Nouvelle catégorie',
    _ => 'Opération locale',
  };
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.blocked, required this.status});

  final bool blocked;
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'conflict' => 'À résoudre',
      'rejected' => 'Refusée',
      _ => 'En attente',
    };
    final color = blocked ? AppColors.error : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
