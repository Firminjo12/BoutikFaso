import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../controllers/notifications_controller.dart';

class NotificationsView extends GetView<NotificationsController> {
  const NotificationsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: 'Notifications',
      child: Obx(() {
        final notifications = controller.notifications;
        final unread = controller.unreadCount;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Restez serein',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        unread > 0
                            ? '$unread notification${unread > 1 ? 's' : ''} à lire'
                            : 'Tout est à jour.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (unread > 0)
                  TextButton(
                    onPressed: controller.markAllRead,
                    child: const Text('Tout lire'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (notifications.isEmpty)
              const _EmptyNotifications()
            else
              for (final notification in notifications) ...[
                _NotificationCard(
                  notification: notification,
                  onTap: () {
                    controller.markRead(notification);
                    _open(notification.kind);
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      }),
    );
  }

  void _open(NotificationKind kind) {
    final route = switch (kind) {
      NotificationKind.lowStock || NotificationKind.outOfStock =>
        AppRoutes.stock,
      NotificationKind.debt => AppRoutes.debts,
      NotificationKind.sync || NotificationKind.backup => AppRoutes.sync,
    };
    Get.toNamed<void>(route);
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (notification.kind) {
      NotificationKind.lowStock => (
        Icons.warning_amber_rounded,
        AppColors.warning,
      ),
      NotificationKind.outOfStock => (
        Icons.remove_shopping_cart_outlined,
        AppColors.error,
      ),
      NotificationKind.debt => (
        Icons.account_balance_wallet_outlined,
        AppColors.error,
      ),
      NotificationKind.sync => (Icons.sync_rounded, AppColors.primary),
      NotificationKind.backup => (Icons.shield_outlined, AppColors.success),
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (!notification.read)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      notification.message,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (notification.amount != null) ...[
                          Text(
                            notification.amount!,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (notification.date != null)
                          Text(
                            formatRelativeDate(notification.date!),
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            size: 38,
            color: AppColors.muted,
          ),
          const SizedBox(height: 10),
          Text(
            'Aucune notification',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text(
            'Les alertes de stock, de dettes et de synchronisation apparaîtront ici.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
