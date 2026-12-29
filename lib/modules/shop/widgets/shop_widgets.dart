import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/shop_controller.dart';

/// Écran d’une étape du dossier : en-tête « Étape n sur 3 », contenu
/// défilant et bouton fixé en bas, sans barre de navigation.
class ShopStepScaffold extends StatelessWidget {
  const ShopStepScaffold({
    required this.step,
    required this.stepLabel,
    required this.children,
    required this.buttonLabel,
    required this.onPressed,
    this.busy = false,
    super.key,
  });

  final int step;
  final String stepLabel;
  final List<Widget> children;
  final String buttonLabel;

  /// `null` : bouton grisé tant que l’étape n’est pas complète.
  final VoidCallback? onPressed;
  final bool busy;

  static const maxWidth = 560.0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: 'Retour',
        onPressed: () {
          if (Get.key.currentState?.canPop() ?? false) {
            Get.back<void>();
          } else {
            Get.offAllNamed<void>(AppRoutes.home);
          }
        },
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Créer ma boutique'),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: _Centered(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StepProgress(step: step, label: stepLabel),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: _Centered(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                disabledBackgroundColor: AppColors.border,
                disabledForegroundColor: AppColors.muted,
              ),
              onPressed: busy ? null : onPressed,
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(buttonLabel),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Contenu limité à [ShopStepScaffold.maxWidth] et centré sur ordinateur.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ShopStepScaffold.maxWidth),
      child: child,
    ),
  );
}

/// « Étape 1 sur 3 » et trois barres de progression.
class StepProgress extends StatelessWidget {
  const StepProgress({required this.step, required this.label, super.key});

  final int step;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Étape $step sur 3',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var index = 1; index <= 3; index++) ...[
            if (index > 1) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: index <= step ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    ],
  );
}

/// Titre et phrase d’introduction d’une étape.
class StepIntro extends StatelessWidget {
  const StepIntro({required this.title, required this.subtitle, super.key});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 14,
            height: 1.45,
          ),
        ),
      ],
    ),
  );
}

/// Cadre en pointillés des zones « Ajouter une photo ».
class DashedBox extends StatelessWidget {
  const DashedBox({required this.child, this.onTap, super.key});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: const _DashedBorderPainter(),
    child: Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: child,
      ),
    ),
  );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(12),
        ).deflate(0.5),
      );
    for (final metric in path.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 8) {
        canvas.drawPath(metric.extractPath(start, start + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}

/// Extensions acceptées, en minuscules et en majuscules : sous Linux, le
/// filtre du sélecteur respecte la casse (« IMG_0042.JPG »).
const _photoExtensions = ['jpg', 'jpeg', 'png', 'webp'];

/// Ouvre le sélecteur d’images et renvoie la photo réduite, ou `null`.
/// Une erreur est montrée plutôt qu’ignorée.
Future<Uint8List?> pickShopPhoto({bool identity = false}) async {
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        ..._photoExtensions,
        for (final extension in _photoExtensions) extension.toUpperCase(),
      ],
    );
    if (files.isEmpty) return null;
    final bytes = await files.first.readAsBytes();
    final photo = await Get.find<ShopController>().preparePhoto(
      bytes,
      identity: identity,
    );
    if (photo == null) {
      Get.snackbar(
        'Photo illisible',
        'Choisissez une photo au format JPG, PNG ou WEBP.',
      );
    }
    return photo;
  } catch (error) {
    debugPrint('Choix de photo impossible : $error');
    Get.snackbar('Photo non ajoutée', 'Le sélecteur a échoué : $error');
    return null;
  }
}

/// Photo du recto ou du verso de la CNIB, à ajouter ou à reprendre.
class IdentityPhotoTile extends StatelessWidget {
  const IdentityPhotoTile({
    required this.label,
    required this.photo,
    required this.onPick,
    super.key,
  });

  final String label;
  final Uint8List? photo;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final image = photo;
    if (image == null) {
      return Semantics(
        button: true,
        label: '$label, ajouter la photo',
        child: DashedBox(
          onTap: onPick,
          child: SizedBox(
            height: 116,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.badge_outlined,
                  color: AppColors.primary,
                  size: 24,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Ajouter la photo',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 92,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF86EFAC)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(image, fit: BoxFit.cover),
              const Positioned(
                right: 8,
                bottom: 8,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.check, color: Colors.white, size: 14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            InkWell(
              onTap: onPick,
              child: const Text(
                'Reprendre',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Pastille d’état : « En cours de vérification », « Dossier refusé »…
class ShopStatusPill extends StatelessWidget {
  const ShopStatusPill({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    super.key,
  });

  const ShopStatusPill.pending({super.key})
    : label = 'En cours de vérification',
      icon = Icons.schedule,
      background = AppColors.warningTint,
      foreground = AppColors.warningText;

  const ShopStatusPill.rejected({super.key})
    : label = 'Dossier refusé',
      icon = Icons.highlight_off,
      background = AppColors.errorTint,
      foreground = const Color(0xFFB91C1C);

  const ShopStatusPill.validated({super.key})
    : label = 'Validée',
      icon = null,
      background = AppColors.surfaceTint,
      foreground = AppColors.primaryDark;

  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: foreground, size: 13),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

/// Carte blanche à bord fin des écrans du dossier.
class ShopCard extends StatelessWidget {
  const ShopCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );
}

/// Liens « Simuler la validation » / « Simuler un refus » : sans serveur,
/// la décision de l’administrateur est simulée.
class DemoDecisionLinks extends StatelessWidget {
  const DemoDecisionLinks({this.allowRejection = true, super.key});

  final bool allowRejection;

  @override
  Widget build(BuildContext context) {
    // La vraie décision vient de l’administration.
    if (!ApiClient.localOnlyMode) return const SizedBox.shrink();
    final shop = Get.find<ShopController>();
    const style = TextStyle(
      color: AppColors.muted,
      fontSize: 12,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.muted,
    );
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          children: [
            InkWell(
              onTap: shop.simulateValidation,
              child: const Text('Simuler la validation', style: style),
            ),
            if (allowRejection)
              InkWell(
                onTap: shop.simulateRejection,
                child: const Text('Simuler un refus', style: style),
              ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Démonstration : sans serveur, la validation est simulée.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ],
    );
  }
}
