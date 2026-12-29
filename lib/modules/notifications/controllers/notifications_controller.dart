import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../clients/models/client.dart';
import '../../products/models/product.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../shop/controllers/shop_controller.dart';
import '../../shop/models/shop_application.dart';
import '../../stock/controllers/stock_controller.dart';

enum NotificationKind {
  lowStock,
  outOfStock,
  debt,
  sync,
  backup,
  shopPending,
  shopRejected,
  shopValidated,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.action,
    this.route,
    this.arguments,
    this.read = false,
  });

  final String id;
  final NotificationKind kind;
  final String title;

  /// Détail et moment, par exemple « Savon BF : 3 unités · il y a 8 min ».
  final String message;

  /// Libellé à droite de la carte : « Voir », « Confirmé », « Locale »…
  final String action;

  /// Écran ouvert par la carte ; sans écran, la carte n’est qu’une information.
  final String? route;
  final Object? arguments;
  final bool read;
}

class NotificationsController extends GetxController {
  final _dismissed = <String>{}.obs;

  StockController get _stock => Get.find<StockController>();
  ClientsController get _clients => Get.find<ClientsController>();
  OfflineSyncService get _sync => Get.find<OfflineSyncService>();

  List<AppNotification> get notifications => [
    ?_shopNotification(),
    ..._stockAlerts(),
    for (final debt in _clients.openDebts)
      if (debt.status == DebtStatus.overdue) _overdueDebt(debt),
    ?_syncNotification(),
    ?_backupNotification(),
  ];

  /// Alertes de stock, la plus récente d’abord.
  List<AppNotification> _stockAlerts() {
    final alerts = [
      for (final product in _stock.alertProducts)
        (product: product, moment: _lastMovement(product.id)),
    ];
    final never = DateTime(0);
    alerts.sort((a, b) => (b.moment ?? never).compareTo(a.moment ?? never));
    return [
      for (final alert in alerts) _stockAlert(alert.product, alert.moment),
    ];
  }

  AppNotification _stockAlert(Product product, DateTime? moment) {
    final out = product.stockStatus == ProductStockStatus.outOfStock;
    final id = 'stock-${product.id}';
    final detail = out
        ? product.name
        : '${product.name} : ${formatCount(product.quantity, 'unité')}';
    return AppNotification(
      id: id,
      kind: out ? NotificationKind.outOfStock : NotificationKind.lowStock,
      title: out ? 'Rupture de stock' : 'Stock faible',
      message: _withMoment(detail, moment),
      action: 'Voir',
      route: AppRoutes.productDetails,
      arguments: product,
      read: _dismissed.contains(id),
    );
  }

  DateTime? _lastMovement(String productId) {
    DateTime? latest;
    for (final movement in _stock.movements) {
      if (movement.productId != productId) continue;
      if (latest == null || movement.date.isAfter(latest)) {
        latest = movement.date;
      }
    }
    return latest;
  }

  AppNotification _overdueDebt(Debt debt) {
    final id = 'debt-${debt.client.id}';
    final firstName = debt.client.name.trim().split(RegExp(r'\s+')).first;
    return AppNotification(
      id: id,
      kind: NotificationKind.debt,
      title: 'Dette en retard',
      message: _withMoment(
        '$firstName : ${formatFcfa(debt.balance)}',
        debt.dueDate,
      ),
      action: 'Voir',
      route: AppRoutes.debtDetail,
      arguments: debt.client.id,
      read: _dismissed.contains(id),
    );
  }

  AppNotification? _syncNotification() {
    final pending = _sync.pendingCount.value;
    final error = _sync.lastError.value;
    final lastSyncAt = _sync.lastSyncAt.value;
    if (error.isNotEmpty) {
      return _syncEntry(
        'sync-error',
        'Synchronisation interrompue',
        error,
        'Voir',
      );
    }
    if (pending > 0) {
      return _syncEntry(
        'sync-pending',
        'Synchronisation en attente',
        '${formatCount(pending, 'opération')} sur cet appareil',
        'Voir',
      );
    }
    if (lastSyncAt == null || _sync.offline.value) return null;
    return _syncEntry(
      'sync-ok-${lastSyncAt.toIso8601String()}',
      'Synchronisation terminée',
      'Données confirmées · à ${formatTime(lastSyncAt)}',
      'Confirmé',
    );
  }

  AppNotification _syncEntry(
    String id,
    String title,
    String message,
    String action,
  ) => AppNotification(
    id: id,
    kind: NotificationKind.sync,
    title: title,
    message: message,
    action: action,
    route: AppRoutes.sync,
    read: _dismissed.contains(id),
  );

  AppNotification? _backupNotification() {
    final savedAt = _sync.lastLocalSaveAt.value;
    if (savedAt == null) return null;
    final id = 'backup-${savedAt.toIso8601String()}';
    return AppNotification(
      id: id,
      kind: NotificationKind.backup,
      title: 'Sauvegarde effectuée',
      message:
          'Copie locale du ${formatShortDate(savedAt)} · à ${formatTime(savedAt)}',
      action: 'Locale',
      read: _dismissed.contains(id),
    );
  }

  /// État du dossier de boutique : seule la dernière décision s’affiche.
  AppNotification? _shopNotification() {
    if (!Get.isRegistered<ShopController>()) return null;
    final shop = Get.find<ShopController>();
    final (kind, at) = switch (shop.status.value) {
      ShopStatus.pending => (
        NotificationKind.shopPending,
        shop.submittedAt.value,
      ),
      ShopStatus.rejected => (
        NotificationKind.shopRejected,
        shop.rejectedAt.value,
      ),
      ShopStatus.validated => (
        NotificationKind.shopValidated,
        shop.validatedAt.value,
      ),
      _ => (null, null),
    };
    // Boutiques antérieures au dossier : pas de décision à annoncer.
    if (kind == null || at == null) return null;
    final id = 'shop-${kind.name}-${at.toIso8601String()}';
    final name = Get.isRegistered<RemoteDataController>()
        ? Get.find<RemoteDataController>().activeMerchantName.value
        : '';
    return switch (kind) {
      NotificationKind.shopPending => AppNotification(
        id: id,
        kind: kind,
        title: 'Dossier en cours de vérification',
        message: 'Envoyé le ${formatShortDate(at)} à ${formatTime(at)}',
        action: 'Suivre',
        route: AppRoutes.home,
        read: _dismissed.contains(id),
      ),
      NotificationKind.shopRejected => AppNotification(
        id: id,
        kind: kind,
        title: 'Dossier refusé',
        message: _withMoment(shop.rejectionTitle.value, at),
        action: 'Corriger',
        route: AppRoutes.shopIdentity,
        read: _dismissed.contains(id),
      ),
      _ => AppNotification(
        id: id,
        kind: kind,
        title: 'Boutique validée',
        message: _withMoment(name, at),
        action: 'Voir',
        route: AppRoutes.myShop,
        read: _dismissed.contains(id),
      ),
    };
  }

  String _withMoment(String detail, DateTime? moment) =>
      moment == null ? detail : '$detail · ${formatRelativeDate(moment)}';

  int get unreadCount =>
      notifications.where((notification) => !notification.read).length;

  void markAllRead() {
    _dismissed.addAll(notifications.map((notification) => notification.id));
    unawaited(_sendRead(_serverIds.values.toList()));
  }

  void markRead(AppNotification notification) {
    _dismissed.add(notification.id);
    final id = _serverIds[_readKey(notification.id)];
    if (id != null) unawaited(_sendRead([id]));
  }

  /// Alertes connues du serveur, par clé de l’alerte affichée.
  final _serverIds = <String, String>{};

  /// L’alerte du dossier porte la date de la décision, écrite autrement par le
  /// serveur : une seule existe à la fois.
  static String _readKey(String id) => id.startsWith('shop-') ? 'shop' : id;

  /// Reprend l’état « lu » du compte, partagé entre ses appareils.
  Future<void> loadRead() async {
    final List<dynamic> items;
    try {
      final response = await ApiClient.instance.dio.get<dynamic>(
        '${ApiClient.instance.merchantPath}/notifications',
        queryParameters: {'limit': 200},
      );
      final data = response.data;
      items = data is Map ? data['items'] as List? ?? const [] : const [];
    } on DioException {
      return; // Les alertes restent calculées sur l’appareil.
    }
    _serverIds.clear();
    final read = <String>{};
    for (final item in items.cast<Map<dynamic, dynamic>>()) {
      final key = switch (item['kind']) {
        'low_stock' || 'out_of_stock' => 'stock-${item['target_id']}',
        'overdue_debt' => 'debt-${item['target_id']}',
        _ => 'shop',
      };
      _serverIds[key] = item['id'].toString();
      if (item['read'] == true) read.add(key);
    }
    for (final id in notifications.map((item) => item.id)) {
      final key = _readKey(id);
      if (!_serverIds.containsKey(key)) continue;
      read.contains(key) ? _dismissed.add(id) : _dismissed.remove(id);
    }
  }

  Future<void> _sendRead(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await ApiClient.instance.dio.post<void>(
        '${ApiClient.instance.merchantPath}/notifications/read',
        data: {'ids': ids},
      );
    } on DioException {
      // Sans Internet, l’alerte reste lue sur cet appareil seulement.
    }
  }
}
