import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_page_frame.dart';

class OfflineLoginView extends StatefulWidget {
  const OfflineLoginView({super.key});

  @override
  State<OfflineLoginView> createState() => _OfflineLoginViewState();
}

class _OfflineLoginViewState extends State<OfflineLoginView> {
  late final AuthController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<AuthController>();
    controller.checkOfflineSession();
  }

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'Connexion hors ligne',
    showNavigation: true,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Obx(
            () => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.success,
                  size: 27,
                ),
                const SizedBox(height: 12),
                Text(
                  'Bienvenue sur\nBoutikFaso',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: AppColors.primaryDark, fontSize: 24),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Retrouvez votre boutique sur cet appareil.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7E5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: Color(0xFF9B6400),
                        size: 19,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          controller.hasOfflineSession.value
                              ? 'Votre session est enregistrée. Vous pouvez ouvrir la boutique sans connexion.'
                              : 'La connexion hors ligne est disponible après une première connexion avec Internet sur cet appareil.',
                          style: const TextStyle(
                            color: Color(0xFF80520A),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed:
                        controller.busy.value ||
                            !controller.hasOfflineSession.value
                        ? null
                        : controller.resumeOffline,
                    child: controller.busy.value
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Ouvrir ma boutique hors ligne'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Get.toNamed<void>(AppRoutes.forgotPassword),
                  child: const Text('Mot de passe oublié ?'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Vos données commerciales restent privées et protégées.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
