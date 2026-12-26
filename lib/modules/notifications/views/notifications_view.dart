import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/notifications_controller.dart';

class NotificationsView extends GetView<NotificationsController> {
  const NotificationsView({super.key});

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Notifications',
    child: Obx(() {
      final notifications = controller.notifications;
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatCount(notifications.length, 'notification'),
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (controller.unreadCount > 0)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 32),
                      ),
                      onPressed: controller.markAllRead,
                      child: const Text(
                        'Tout lire',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (notifications.isEmpty)
                const _EmptyNotifications()
              else
                for (final notification in notifications)
                  _NotificationCard(
                    notification: notification,
                    onTap: notification.route == null
                        ? null
                        : () {
                            controller.markRead(notification);
                            // L’accueil se rouvre, il ne s’empile pas.
                            if (notification.route == AppRoutes.home) {
                              Get.offAllNamed<void>(AppRoutes.home);
                              return;
                            }
                            Get.toNamed<void>(
                              notification.route!,
                              arguments: notification.arguments,
                            );
                          },
                  ),
              const AppNotice(
                title: 'Restez serein',
                message:
                    'Une sauvegarde locale ne remplace pas une synchronisation. '
                    'Connectez-vous dès que possible pour mettre vos données à '
                    'l’abri.',
              ),
            ],
          ),
        ),
      );
    }),
  );
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (notification.kind) {
      NotificationKind.lowStock ||
      NotificationKind.outOfStock ||
      NotificationKind.backup => Icons.inventory_2_outlined,
      NotificationKind.debt => Icons.receipt_long_outlined,
      NotificationKind.sync => Icons.sync,
      NotificationKind.shopPending => Icons.schedule,
      NotificationKind.shopRejected => Icons.highlight_off,
      NotificationKind.shopValidated => Icons.storefront_outlined,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 165),
                      child: Text(
                        notification.title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 165),
                      child: Text(
                        notification.message,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                notification.action,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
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
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        children: [
          Text(
            'Aucune notification',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Les alertes de stock, de dettes et de synchronisation '
            'apparaîtront ici.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
