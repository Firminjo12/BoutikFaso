import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../widgets/desktop_home.dart';
import '../widgets/mobile_home.dart';
import '../widgets/offline_home.dart';
import '../../shop/controllers/shop_controller.dart';
import '../../shop/models/shop_application.dart';
import '../../shop/shop_access.dart';
import '../../shop/widgets/shop_home.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final offline = Get.find<OfflineSyncService>().offline.value;
    final status = Get.find<ShopController>().status.value;
    if (status != null && status != ShopStatus.validated) {
      return AppShell(
        title: 'Accueil',
        child: ShopStatusHome(status: status),
      );
    }
    return AppShell(
      title: offline ? 'Accueil · Hors ligne' : 'Accueil',
      child: MediaQuery.sizeOf(context).width >= 900
          ? const DesktopHome()
          // L’accueil hors ligne ne parle que de ventes.
          : offline && ShopAccess.opens(AppRoutes.sales)
          ? const OfflineHome()
          : const MobileHome(),
    );
  });
}
