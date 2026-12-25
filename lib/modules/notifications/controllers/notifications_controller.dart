import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/utils/formatters.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../stock/controllers/stock_controller.dart';

enum NotificationKind { lowStock, outOfStock, debt, sync, backup }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    this.date,
    this.amount,
    this.read = false,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String message;
  final DateTime? date;
  final String? amount;
  final bool read;
}

class NotificationsController extends GetxController {
  final _dismissed = <String>{}.obs;

  StockController get _stock => Get.find<StockController>();
  ClientsController get _clients => Get.find<ClientsController>();
  OfflineSyncService get _sync => Get.find<OfflineSyncService>();

  List<AppNotification> get notifications {
    final entries = <AppNotification>[];

    for (final product in _stock.alertProducts.take(4)) {
      final outOfStock = product.quantity == 0;
      entries.add(
        AppNotification(
          id: 'stock-${product.id}',
          kind: outOfStock
              ? NotificationKind.outOfStock
              : NotificationKind.lowStock,
          title: outOfStock ? 'Rupture de stock' : 'Stock faible',
          message: outOfStock
              ? '${product.name} : plus aucune unité'
              : '${product.name} : ${product.quantity} unité(s) restante(s)',
          amount: product.quantity == 0 ? null : '${product.quantity}',
          read: _dismissed.contains('stock-${product.id}'),
        ),
      );
    }

    final debtors =
        _clients.clients
            .where((client) => client.outstandingBalance > 0)
            .toList()
          ..sort(
            (a, b) => b.outstandingBalance.compareTo(a.outstandingBalance),
          );
    for (final client in debtors.take(3)) {
      entries.add(
        AppNotification(
          id: 'debt-${client.id}',
          kind: NotificationKind.debt,
          title: 'Dette en cours',
          message: client.name,
          amount: formatFcfa(client.outstandingBalance),
          read: _dismissed.contains('debt-${client.id}'),
        ),
      );
    }

    final pending = _sync.pendingCount.value;
    final lastError = _sync.lastError.value;
    final lastSyncAt = _sync.lastSyncAt.value;
    if (lastError.isNotEmpty) {
      entries.add(
        AppNotification(
          id: 'sync-error',
          kind: NotificationKind.sync,
          title: 'Synchronisation en attente',
          message: lastError,
          date: lastSyncAt,
          read: _dismissed.contains('sync-error'),
        ),
      );
    } else if (pending > 0) {
      entries.add(
        AppNotification(
          id: 'sync-pending',
          kind: NotificationKind.sync,
          title: 'Synchronisation',
          message:
              '$pending opération${pending > 1 ? 's' : ''} en attente sur cet appareil',
          date: lastSyncAt,
          read: _dismissed.contains('sync-pending'),
        ),
      );
    } else if (lastSyncAt != null && !_sync.offline.value) {
      entries.add(
        AppNotification(
          id: 'sync-ok',
          kind: NotificationKind.sync,
          title: 'Synchronisation terminée',
          message: 'Données confirmées par le serveur.',
          date: lastSyncAt,
          read: _dismissed.contains('sync-ok'),
        ),
      );
    }

    entries.add(
      AppNotification(
        id: 'backup',
        kind: NotificationKind.backup,
        title: 'Sauvegarde locale',
        message: 'Vos données sont conservées sur cet appareil.',
        date: lastSyncAt,
        read: _dismissed.contains('backup'),
      ),
    );

    return entries;
  }

  int get unreadCount =>
      notifications.where((notification) => !notification.read).length;

  void markAllRead() {
    _dismissed.addAll(notifications.map((notification) => notification.id));
  }

  void markRead(AppNotification notification) {
    _dismissed.add(notification.id);
  }
}
