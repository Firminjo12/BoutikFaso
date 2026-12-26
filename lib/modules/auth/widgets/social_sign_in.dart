import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_theme.dart';

enum SocialProvider {
  google('Google'),
  facebook('Facebook');

  const SocialProvider(this.label);

  final String label;
}

/// « ou », puis « Continuer avec Google » et « Continuer avec Facebook ».
///
/// Sans serveur, la connexion par un compte Google ou Facebook ne peut pas
/// être vérifiée : le bouton l’annonce au lieu de faire semblant.
class SocialSignInButtons extends StatelessWidget {
  const SocialSignInButtons({required this.enabled, super.key});

  final bool enabled;

  static void _unavailable(SocialProvider provider) => Get.snackbar(
    'Connexion avec ${provider.label}',
    'Elle sera disponible une fois le serveur branché. Utilisez votre '
        'téléphone et votre mot de passe en attendant.',
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(child: Divider(color: AppColors.border)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'ou',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
            Expanded(child: Divider(color: AppColors.border)),
          ],
        ),
      ),
      for (final provider in SocialProvider.values) ...[
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.text),
          onPressed: enabled ? () => _unavailable(provider) : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              switch (provider) {
                SocialProvider.google => const _GoogleLogo(),
                SocialProvider.facebook => const _FacebookLogo(),
              },
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Continuer avec ${provider.label}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (provider != SocialProvider.values.last) const SizedBox(height: 12),
      ],
    ],
  );
}

/// « f » blanc sur le rond bleu de Facebook.
class _FacebookLogo extends StatelessWidget {
  const _FacebookLogo();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.bottomCenter,
    decoration: const BoxDecoration(
      color: Color(0xFF1877F2),
      shape: BoxShape.circle,
    ),
    child: const Text(
      'f',
      style: TextStyle(
        color: Colors.white,
        fontSize: 17,
        height: 1.05,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// « G » de Google en quatre couleurs.
class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.square(20), painter: _GooglePainter());
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    double deg(double value) => value * pi / 180;
    // Angles depuis 3 h, sens horaire.
    canvas
      ..drawArc(rect, deg(-40), deg(85), false, arc(const Color(0xFF4285F4)))
      ..drawArc(rect, deg(45), deg(90), false, arc(const Color(0xFF34A853)))
      ..drawArc(rect, deg(135), deg(90), false, arc(const Color(0xFFFBBC05)))
      ..drawArc(rect, deg(225), deg(95), false, arc(const Color(0xFFEA4335)));
    // Barre horizontale du G.
    canvas.drawRect(
      Rect.fromLTWH(
        size.width / 2,
        size.height / 2 - stroke / 2,
        size.width / 2 - stroke / 4,
        stroke,
      ),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}
