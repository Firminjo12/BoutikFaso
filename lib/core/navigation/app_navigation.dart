import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../routes/app_routes.dart';
import '../theme/app_theme.dart';
import '../api/remote_data_controller.dart';
import '../api/offline_sync_service.dart';
import '../api/api_client.dart';
import '../../modules/products/controllers/products_controller.dart';
import '../../modules/notifications/controllers/notifications_controller.dart';
import '../../modules/auth/controllers/auth_controller.dart';
import '../../modules/home/views/account_dialogs.dart';
import '../../modules/shop/controllers/shop_controller.dart';
import '../../modules/shop/models/shop_application.dart';
import '../../modules/shop/shop_access.dart';
import '../../modules/shop/widgets/shop_widgets.dart';
import 'navigation_item.dart';

class AppShell extends StatelessWidget {
  const AppShell({
    required this.title,
    required this.child,
    this.mobileTab,
    this.showBack = true,
    super.key,
  });

  final String title;
  final Widget child;

  /// `false` : écran d’aboutissement sans flèche de retour.
  final bool showBack;

  /// Onglet mobile à surligner quand la route ne suffit pas à le déduire.
  final String? mobileTab;

  static const _desktopItems = <NavigationItem>[
    NavigationItem('Tableau de bord', Icons.home_outlined, '/dashboard'),
    NavigationItem('Caisse', Icons.account_balance_wallet_outlined, '/sales'),
    NavigationItem('Produits', Icons.inventory_2_outlined, '/products'),
    NavigationItem('Stock', Icons.inventory_2_outlined, '/stock'),
    NavigationItem('Clients', Icons.people_outline, '/clients'),
    NavigationItem('Dettes', Icons.receipt_long_outlined, '/debts'),
    NavigationItem(
      'Dépenses',
      Icons.account_balance_wallet_outlined,
      '/expenses',
    ),
    NavigationItem('Rapports', Icons.bar_chart_outlined, '/reports'),
    NavigationItem('Paramètres', Icons.settings_outlined, '/settings'),
  ];

  static const _mobileItems = <NavigationItem>[
    NavigationItem('Accueil', Icons.home_outlined, '/dashboard'),
    NavigationItem('Stock', Icons.inventory_2_outlined, '/stock'),
    NavigationItem('Caisse', Icons.account_balance_wallet_outlined, '/sales'),
    NavigationItem('Dettes', Icons.receipt_long_outlined, '/debts'),
    NavigationItem('Menu', Icons.menu_rounded, '/menu'),
  ];

  /// Entrées ouvertes par l’état de la boutique : sans boutique, l’accueil
  /// et les paramètres ; en vérification, le catalogue en plus ; validée,
  /// tout.
  static List<NavigationItem> _allowed(
    List<NavigationItem> items,
    ShopStatus? status,
  ) => switch (status) {
    null || ShopStatus.validated => items,
    ShopStatus.none =>
      items
          .where(
            (item) =>
                item.route == AppRoutes.home ||
                item.route == AppRoutes.settings,
          )
          .toList(),
    _ =>
      items
          .where(
            (item) => const [
              AppRoutes.home,
              AppRoutes.products,
              AppRoutes.stock,
              AppRoutes.settings,
              AppRoutes.menu,
            ].contains(item.route),
          )
          .toList(),
  };

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ShopController>()) return _build(context, null);
    final shop = Get.find<ShopController>();
    return Obx(() => _build(context, shop.status.value));
  }

  Widget _build(BuildContext context, ShopStatus? status) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final currentRoute = Get.currentRoute;
    List<NavigationItem> visible(List<NavigationItem> items) => _allowed(
      items,
      status,
    ).where((item) => ShopAccess.opens(item.route)).toList();
    final desktopItems = visible(_desktopItems);
    final mobileItems = visible(_mobileItems);

    if (isWide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              _DesktopNavigation(
                items: desktopItems,
                currentRoute: currentRoute,
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    _DesktopHeader(status: status),
                    const Divider(height: 1),
                    if (!_desktopItems.any(
                      (item) => item.route == currentRoute,
                    ))
                      _DesktopSubpageTitle(title: title),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final tab = mobileTab ?? currentRoute;
    final tabRoute = mobileItems.any((item) => item.route == tab)
        ? tab
        : switch (currentRoute) {
            AppRoutes.products ||
            AppRoutes.productDetails ||
            AppRoutes.productForm ||
            AppRoutes.productSaved ||
            AppRoutes.stockMovement =>
              ShopAccess.opens(AppRoutes.stock)
                  ? AppRoutes.stock
                  : AppRoutes.menu,
            AppRoutes.sales ||
            AppRoutes.basket ||
            AppRoutes.payment ||
            AppRoutes.creditClient ||
            AppRoutes.creditSale ||
            AppRoutes.saleConfirmation ||
            AppRoutes.saleReceipt => AppRoutes.sales,
            AppRoutes.debts ||
            AppRoutes.debtDetail ||
            AppRoutes.repayment ||
            AppRoutes.repaymentConfirmation => AppRoutes.debts,
            AppRoutes.home => AppRoutes.home,
            _ => AppRoutes.menu,
          };
    final selectedMobileIndex = mobileItems.indexWhere(
      (item) => item.route == tabRoute,
    );
    // Accueil d’une boutique pas encore validée : logo, pas de retour.
    final shopHome =
        currentRoute == AppRoutes.home &&
        status != null &&
        status != ShopStatus.validated;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: shopHome
            ? const Icon(Icons.storefront_outlined)
            : showBack
            ? IconButton(
                tooltip: 'Retour',
                onPressed: () {
                  if (Get.key.currentState?.canPop() ?? false) {
                    Get.back<void>();
                  } else if (currentRoute != AppRoutes.home) {
                    Get.offAllNamed<void>(AppRoutes.home);
                  } else {
                    Get.offAllNamed<void>(AppRoutes.menu);
                  }
                },
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        titleSpacing: shopHome || showBack ? null : 20,
        title: Text(title),
        actions: [
          if (showBack || shopHome) const _NotificationBell(),
          if (status == ShopStatus.none) const _AccountMenu(),
          const SizedBox(width: 12),
        ],
      ),
      body: child,
      // Sans boutique, une seule chose à faire : la créer. Pas de barre.
      bottomNavigationBar: status == ShopStatus.none
          ? null
          : _MobileNavigation(
              items: mobileItems,
              selectedIndex: selectedMobileIndex,
            ),
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({required this.items, required this.selectedIndex});

  final List<NavigationItem> items;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.surface,
      border: Border(top: BorderSide(color: AppColors.border)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 83,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              for (final (index, item) in items.indexed)
                Expanded(child: _tile(item, index == selectedIndex)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _tile(NavigationItem item, bool selected) => Semantics(
    button: true,
    selected: selected,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5),
      child: Material(
        color: selected ? AppColors.surfaceTint : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _navigate(item),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, color: AppColors.primary, size: 24),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                style: TextStyle(
                  color: selected ? AppColors.primary : AppColors.muted,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SyncIndicator extends StatelessWidget {
  const _SyncIndicator();

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<OfflineSyncService>()) return const SizedBox.shrink();
    final sync = Get.find<OfflineSyncService>();
    return Obx(() {
      final waiting = sync.pendingCount.value;
      final failed = sync.lastError.value.isNotEmpty;
      final blocked = sync.conflicts.value;
      final localOnly = ApiClient.localOnlyMode;
      final label = blocked > 0
          ? '$blocked à résoudre'
          : sync.offline.value && waiting > 0
          ? 'Hors ligne · $waiting en attente'
          : sync.offline.value
          ? 'Hors ligne'
          : waiting > 0
          ? '$waiting en attente'
          : sync.syncing.value
          ? 'Synchronisation'
          : localOnly
          ? 'Mode local'
          : 'En ligne · Synchronisé';
      final color = failed || blocked > 0 ? AppColors.error : AppColors.primary;
      final tooltipMessage = sync.lastError.value.isNotEmpty
          ? sync.lastError.value
          : blocked > 0
          ? 'Certaines opérations nécessitent une résolution.'
          : 'Voir l’état de synchronisation.';
      void openSync() {
        if (Get.currentRoute == AppRoutes.sync) {
          sync.synchronize();
        } else {
          Get.toNamed<void>(AppRoutes.sync);
        }
      }

      return Tooltip(
        message: tooltipMessage,
        child: TextButton(
          onPressed: openSync,
          child: Text(label, style: TextStyle(color: color, fontSize: 12)),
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
        icon: const Icon(Icons.notifications_none_outlined),
      );
    });
  }
}

/// Sans boutique, sur mobile : compte, préférences et déconnexion.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Mon compte',
    icon: const Icon(Icons.account_circle_outlined),
    onSelected: (value) => switch (value) {
      'account' => openAccountDialog(),
      'preferences' => openPreferencesDialog(),
      _ => Get.find<AuthController>().logout(),
    },
    itemBuilder: (context) => const [
      PopupMenuItem(value: 'account', child: Text('Mon compte')),
      PopupMenuItem(value: 'preferences', child: Text('Préférences')),
      PopupMenuItem(
        value: 'logout',
        child: Text('Se déconnecter', style: TextStyle(color: AppColors.error)),
      ),
    ],
  );
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({required this.items, required this.currentRoute});

  final List<NavigationItem> items;
  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      width: 240,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: _Brand(),
          ),
          for (final item in items)
            _NavigationTile(
              item: item,
              selected:
                  item.route == currentRoute ||
                  currentRoute.startsWith('${item.route}/'),
              onTap: () => _navigate(item),
            ),
          // Sans boutique, pas de nom à afficher.
          if (items.length > 2) const _StoreName(),
        ],
      ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({required this.status});

  final ShopStatus? status;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 79,
      color: AppColors.surface,
      padding: const EdgeInsets.only(left: 18, right: 24),
      child: Row(
        children: [
          SizedBox(
            width: 290,
            child: status == ShopStatus.none ? null : const _ShopSearch(),
          ),
          if (status == null || status == ShopStatus.validated)
            const _SyncIndicator()
          else
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: switch (status) {
                  ShopStatus.none => const Text(
                    'Aucune boutique',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ShopStatus.rejected => const ShopStatusPill.rejected(),
                  _ => const ShopStatusPill(
                    label: 'En vérification',
                    icon: null,
                    background: AppColors.warningTint,
                    foreground: AppColors.warningText,
                  ),
                },
              ),
            ),
          const SizedBox(width: 10),
          const IconTheme(
            data: IconThemeData(color: AppColors.primary, size: 24),
            child: _NotificationBell(),
          ),
          const SizedBox(width: 18),
          const Flexible(child: _MerchantMenu()),
        ],
      ),
    );
  }
}

/// Recherche de l’en-tête : ouvre le catalogue filtré sur la saisie.
class _ShopSearch extends StatelessWidget {
  const _ShopSearch();

  @override
  Widget build(BuildContext context) => TextField(
    textInputAction: TextInputAction.search,
    decoration: const InputDecoration(
      hintText: 'Rechercher dans votre boutique',
      prefixIcon: Icon(Icons.search),
      prefixIconConstraints: BoxConstraints(minWidth: 54),
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
    onSubmitted: (value) {
      if (!Get.isRegistered<ProductsController>()) return;
      Get.find<ProductsController>().searchQuery.value = value.trim();
      if (Get.currentRoute != AppRoutes.products) {
        Get.offAllNamed<void>(AppRoutes.products);
      }
    },
  );
}

/// Titre et retour des pages secondaires, absentes de la barre latérale.
class _DesktopSubpageTitle extends StatelessWidget {
  const _DesktopSubpageTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 32, 0),
    child: Row(
      children: [
        if (Get.key.currentState?.canPop() ?? false)
          IconButton(
            tooltip: 'Retour',
            onPressed: Get.back<void>,
            icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          ),
        const SizedBox(width: 8),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
      ],
    ),
  );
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Material(
      color: selected ? AppColors.surfaceTint : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(item.icon, size: 24, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? AppColors.primary : AppColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Icon(Icons.storefront_outlined, color: AppColors.primary, size: 24),
      SizedBox(width: 12),
      Flexible(
        child: Text(
          'BoutikFaso',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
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
        final user = controller.activeUserName.value;
        final name = user.isNotEmpty
            ? user
            : controller.activeMerchantName.value;
        return Text(
          name.isEmpty ? 'Ma boutique' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall,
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

class _StoreName extends StatelessWidget {
  const _StoreName();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
    child: Obx(
      () => Text(
        Get.find<RemoteDataController>().activeMerchantName.value,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ),
  );
}

void _navigate(NavigationItem item) {
  if (Get.currentRoute != item.route) Get.offAllNamed<void>(item.route);
}
