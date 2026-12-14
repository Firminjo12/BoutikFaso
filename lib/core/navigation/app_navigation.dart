import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../routes/app_routes.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import '../api/remote_data_controller.dart';
import '../api/offline_sync_service.dart';
import '../../modules/notifications/controllers/notifications_controller.dart';
import 'navigation_item.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  static const _desktopItems = <NavigationItem>[
    NavigationItem('Tableau de bord', Icons.dashboard_outlined, '/dashboard'),
    NavigationItem('Caisse', Icons.point_of_sale_outlined, '/sales'),
    NavigationItem('Produits', Icons.inventory_2_outlined, '/products'),
    NavigationItem('Stock', Icons.warehouse_outlined, '/stock'),
    NavigationItem('Clients', Icons.people_outline, '/clients'),
    NavigationItem('Dettes', Icons.account_balance_wallet_outlined, '/debts'),
    NavigationItem('Dépenses', Icons.receipt_long_outlined, '/expenses'),
    NavigationItem('Rapports', Icons.bar_chart_outlined, '/reports'),
    NavigationItem('Paramètres', Icons.settings_outlined, '/settings'),
  ];

  static const _mobileItems = <NavigationItem>[
    NavigationItem('Accueil', Icons.home_outlined, '/dashboard'),
    NavigationItem('Stock', Icons.warehouse_outlined, '/stock'),
    NavigationItem('Caisse', Icons.point_of_sale_outlined, '/sales'),
    NavigationItem('Dettes', Icons.account_balance_wallet_outlined, '/debts'),
    NavigationItem('Menu', Icons.menu_rounded, '/menu'),
  ];

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final currentRoute = Get.currentRoute;

    if (isWide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              _DesktopNavigation(
                items: _desktopItems,
                currentRoute: currentRoute,
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    _DesktopHeader(title: title),
                    const Divider(height: 1),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final selectedIndex = _mobileItems.indexWhere(
      (item) => item.route == currentRoute,
    );
    final mobileItem = _mobileItems.firstWhereOrNull(
      (item) => item.route == currentRoute,
    );
    final isMobileTab = mobileItem != null;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isMobileTab
            ? null
            : IconButton(
                tooltip: 'Retour',
                onPressed: () {
                  if (Get.key.currentState?.canPop() ?? false) {
                    Get.back<void>();
                  } else {
                    Get.offAllNamed<void>(AppRoutes.menu);
                  }
                },
                icon: const Icon(Icons.arrow_back),
              ),
        title: Text(isMobileTab ? mobileItem.label : title),
        actions: [
          const _SyncIndicator(compact: true),
          const _NotificationBell(),
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: _MerchantMenu(),
          ),
        ],
      ),
      body: child,
      bottomNavigationBar: isMobileTab
          ? NavigationBar(
              selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
              onDestinationSelected: (index) => _navigate(_mobileItems[index]),
              destinations: [
                for (final item in _mobileItems)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.icon, color: AppColors.primary),
                    label: item.label,
                  ),
              ],
            )
          : null,
    );
  }
}

class _SyncIndicator extends StatelessWidget {
  const _SyncIndicator({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<OfflineSyncService>()) return const SizedBox.shrink();
    final sync = Get.find<OfflineSyncService>();
    return Obx(() {
      final waiting = sync.pendingCount.value;
      final failed = sync.lastError.value.isNotEmpty;
      final blocked = sync.conflicts.value;
      final label = blocked > 0
          ? '$blocked à résoudre'
          : waiting > 0
          ? '$waiting en attente'
          : sync.syncing.value
          ? 'Synchronisation'
          : 'Synchronisé';
      final color = failed || blocked > 0
          ? Theme.of(context).colorScheme.error
          : waiting > 0 || sync.syncing.value
          ? Theme.of(context).colorScheme.tertiary
          : Theme.of(context).colorScheme.primary;
      final tooltipMessage = sync.lastError.value.isNotEmpty
          ? sync.lastError.value
          : blocked > 0
          ? 'Certaines opérations nécessitent une résolution.'
          : 'Voir l’état de synchronisation.';
      void openSync() {
        if (Get.currentRoute == AppRoutes.sync) {
          if (blocked > 0) {
            sync.retryBlocked();
          } else {
            sync.syncNow();
          }
        } else {
          Get.toNamed<void>(AppRoutes.sync);
        }
      }

      if (compact) {
        return IconButton(
          tooltip: tooltipMessage,
          onPressed: openSync,
          icon: Icon(
            failed ? Icons.cloud_off : Icons.cloud_done_outlined,
            color: color,
            size: 20,
          ),
        );
      }
      return Tooltip(
        message: tooltipMessage,
        child: TextButton.icon(
          onPressed: openSync,
          icon: Icon(
            failed ? Icons.cloud_off : Icons.cloud_done_outlined,
            color: color,
            size: 18,
          ),
          label: Text(label, style: TextStyle(color: color, fontSize: 12)),
        ),
      );
    });
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<NotificationsController>()) {
      return const SizedBox.shrink();
    }
    final notifications = Get.find<NotificationsController>();
    return Obx(() {
      final unread = notifications.unreadCount;
      return IconButton(
        tooltip: unread > 0
            ? '$unread notification${unread > 1 ? 's' : ''} à lire'
            : 'Notifications',
        onPressed: () {
          if (Get.currentRoute != AppRoutes.notifications) {
            Get.toNamed<void>(AppRoutes.notifications);
          }
        },
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 9 ? '9+' : '$unread'),
          child: const Icon(Icons.notifications_none_rounded),
        ),
      );
    });
  }
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({required this.items, required this.currentRoute});

  final List<NavigationItem> items;
  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 246,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 22, 22, 28),
            child: _Brand(),
          ),
          for (final item in items)
            _NavigationTile(
              item: item,
              selected: item.route == currentRoute,
              onTap: () => _navigate(item),
            ),
          const Padding(padding: EdgeInsets.all(16), child: _StoreCard()),
        ],
      ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            const _SyncIndicator(),
            const _NotificationBell(),
            const SizedBox(width: 12),
            const _MerchantMenu(),
          ],
        ),
      ),
    );
  }
}

class _NavigationTile extends StatelessWidget {
  const _NavigationTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavigationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        leading: Icon(item.icon, size: 21),
        title: Text(item.label),
        selected: selected,
        selectedColor: AppColors.primary,
        selectedTileColor: AppColors.surfaceTint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        dense: true,
        onTap: onTap,
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 21,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'Boutik Faso',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _MerchantMenu extends StatelessWidget {
  const _MerchantMenu();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<RemoteDataController>();
    return PopupMenuButton<String>(
      tooltip: 'Changer de commerçant',
      onSelected: (value) async {
        if (value == 'add') {
          final name = await Get.dialog<String>(const _AddWorkspaceDialog());
          if (name == null) return;
          if (await controller.addMerchant(name)) {
            Get.offAllNamed<void>(AppRoutes.home);
          }
          return;
        }
        final id = value.startsWith('switch:') ? value.substring(7) : '';
        if (await controller.switchMerchant(id)) {
          Get.offAllNamed<void>(AppRoutes.home);
        }
      },
      itemBuilder: (context) => [
        for (final membership in controller.merchants)
          PopupMenuItem<String>(
            value: 'switch:${membership['merchant']['id']}',
            child: Row(
              children: [
                Icon(
                  membership['merchant']['id'].toString() ==
                          controller.activeMerchantId.value
                      ? Icons.check_circle
                      : Icons.store_outlined,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(membership['merchant']['name'].toString()),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'add',
          child: Row(
            children: [
              Icon(Icons.add_business_outlined, size: 18),
              SizedBox(width: 10),
              Text('Ajouter un commerçant'),
            ],
          ),
        ),
      ],
      child: Obx(() {
        final name = controller.activeMerchantName.value;
        final initials = name
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .take(2)
            .map((part) => part[0].toUpperCase())
            .join();
        return CircleAvatar(
          radius: 17,
          backgroundColor: AppColors.surfaceTint,
          foregroundColor: AppColors.primary,
          child: Text(
            initials.isEmpty ? 'BF' : initials,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      }),
    );
  }
}

class _AddWorkspaceDialog extends StatefulWidget {
  const _AddWorkspaceDialog();

  @override
  State<_AddWorkspaceDialog> createState() => _AddWorkspaceDialogState();
}

class _AddWorkspaceDialogState extends State<_AddWorkspaceDialog> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ajouter un commerçant'),
    content: TextField(
      controller: _nameController,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(labelText: 'Nom de la boutique'),
      onSubmitted: (value) => Get.back<String>(result: value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Get.back<String>(),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Get.back<String>(result: _nameController.text.trim()),
        child: const Text('Ajouter'),
      ),
    ],
  );
}

class _StoreCard extends StatelessWidget {
  const _StoreCard();

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => SectionCard(
        title: 'Boutique connectée',
        subtitle: Get.find<RemoteDataController>().activeMerchantName.value,
        child: const Row(
          children: [
            Icon(Icons.cloud_done_outlined, size: 17, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Données sur le serveur'),
          ],
        ),
      ),
    );
  }
}

void _navigate(NavigationItem item) {
  if (Get.currentRoute != item.route) Get.offAllNamed<void>(item.route);
}
