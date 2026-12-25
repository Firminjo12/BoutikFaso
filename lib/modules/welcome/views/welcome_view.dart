import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/auth_page_frame.dart';

class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key});

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'BoutikFaso',
    onRootBack: SystemNavigator.pop,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(flex: 203),
              const Icon(
                Icons.storefront_outlined,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(height: 20),
              const Text(
                'BoutikFaso',
                style: TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 40,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Votre boutique,\nmieux organisée.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 20,
                  height: 1.4,
                ),
              ),
              const Spacer(flex: 198),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Get.toNamed<void>(AppRoutes.auth),
                  child: const Text('Commencer'),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Conçu pour votre commerce.\nDisponible même sans connexion.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(flex: 75),
            ],
          ),
        ),
      ),
    ),
  );
}
