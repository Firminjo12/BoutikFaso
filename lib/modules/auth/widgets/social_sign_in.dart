import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../services/google_button_stub.dart'
    if (dart.library.js_interop) '../services/google_button_web.dart';
import '../services/social_auth.dart';

/// Ouvre la fenêtre du fournisseur et passe son jeton à [onToken]. Un échec
/// ou un service indisponible est expliqué plutôt qu’ignoré.
Future<void> _signIn(
  SocialProvider provider,
  void Function(SocialToken token) onToken,
) async {
  final auth = SocialAuth.instance;
  if (!auth.isAvailable(provider)) {
    Get.snackbar(
      'Connexion avec ${provider.label}',
      ApiClient.localOnlyMode
          ? 'Elle sera disponible une fois le serveur branché. Utilisez '
                'votre téléphone et votre mot de passe en attendant.'
          : 'Elle n’est pas encore proposée sur cet appareil. Utilisez '
                'votre téléphone et votre mot de passe.',
    );
    return;
  }
  try {
    final token = await auth.signIn(provider);
    if (token != null) onToken(token);
  } on SocialFailure catch (failure) {
    Get.snackbar('Connexion avec ${provider.label}', failure.message);
  }
}

/// Dans un navigateur, le jeton Google arrive par le bouton officiel.
mixin _GoogleWebTokens<T extends StatefulWidget> on State<T> {
  StreamSubscription<SocialToken>? _googleTokens;

  void onGoogleToken(SocialToken token);

  @override
  void initState() {
    super.initState();
    final auth = SocialAuth.instance..prepare();
    if (auth.usesGoogleButton) {
      _googleTokens = auth.googleTokens.listen(onGoogleToken);
    }
  }

  @override
  void dispose() {
    _googleTokens?.cancel();
    super.dispose();
  }
}

/// « ou », puis deux boutons ronds : Facebook et Google.
class SocialSignInButtons extends StatefulWidget {
  const SocialSignInButtons({
    required this.enabled,
    required this.onToken,
    super.key,
  });

  final bool enabled;
  final void Function(SocialProvider provider, SocialToken token) onToken;

  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons>
    with _GoogleWebTokens {
  @override
  void onGoogleToken(SocialToken token) {
    if (widget.enabled) widget.onToken(SocialProvider.google, token);
  }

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
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _RoundButton(
            provider: SocialProvider.facebook,
            onTap: widget.enabled
                ? () => _signIn(
                    SocialProvider.facebook,
                    (token) => widget.onToken(SocialProvider.facebook, token),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          if (SocialAuth.instance.usesGoogleButton)
            SizedBox.square(
              dimension: 48,
              child: Center(child: googleWebButton(48, icon: true)),
            )
          else
            _RoundButton(
              provider: SocialProvider.google,
              onTap: widget.enabled
                  ? () => _signIn(
                      SocialProvider.google,
                      (token) => widget.onToken(SocialProvider.google, token),
                    )
                  : null,
            ),
        ],
      ),
    ],
  );
}

/// « Continuer avec Google » sur toute la largeur : rattacher un service
/// au compte, dans les paramètres.
class SocialButton extends StatefulWidget {
  const SocialButton({
    required this.provider,
    required this.enabled,
    required this.onToken,
    super.key,
  });

  final SocialProvider provider;
  final bool enabled;
  final void Function(SocialToken token) onToken;

  @override
  State<SocialButton> createState() => _SocialButtonState();
}

class _SocialButtonState extends State<SocialButton> with _GoogleWebTokens {
  bool get _officialGoogle =>
      widget.provider == SocialProvider.google &&
      SocialAuth.instance.usesGoogleButton;

  @override
  void onGoogleToken(SocialToken token) {
    if (_officialGoogle && widget.enabled) widget.onToken(token);
  }

  @override
  Widget build(BuildContext context) {
    if (_officialGoogle) {
      return LayoutBuilder(
        builder: (context, constraints) =>
            Center(child: googleWebButton(constraints.maxWidth)),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(foregroundColor: AppColors.text),
      onPressed: widget.enabled
          ? () => _signIn(widget.provider, widget.onToken)
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          switch (widget.provider) {
            SocialProvider.google => const _GoogleLogo(),
            SocialProvider.facebook => const _FacebookLogo(),
          },
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              'Continuer avec ${widget.provider.label}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Premier passage par Google ou Facebook : le serveur demande le téléphone
/// du compte. Renvoie le numéro, ou `null` si l’utilisateur renonce.
Future<String?> askSocialPhone({String? error}) =>
    Get.dialog<String>(_PhoneDialog(error: error), barrierDismissible: false);

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog({this.error});

  final String? error;

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Get.back<String>(result: _phone.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => MockupDialog(
    children: [
      Text('Votre téléphone', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text(
        'Il identifie votre compte BoutikFaso et permet de vous joindre.',
        style: TextStyle(color: AppColors.muted, fontSize: 14),
      ),
      if (widget.error case final error?) ...[
        const SizedBox(height: 12),
        Text(error, style: const TextStyle(color: AppColors.error)),
      ],
      const SizedBox(height: 16),
      Form(
        key: _formKey,
        child: LabeledField(
          label: 'Téléphone',
          child: TextFormField(
            controller: _phone,
            autofocus: true,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: '+226 70 12 34 56'),
            validator: (value) =>
                (value ?? '').replaceAll(RegExp(r'\D'), '').length < 8
                ? 'Numéro incomplet : 8 chiffres attendus.'
                : null,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: _submit, child: const Text('Continuer')),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () => Get.back<String>(),
        child: const Text('Annuler'),
      ),
    ],
  );
}

/// Bouton rond au logo du service.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.provider, required this.onTap});

  final SocialProvider provider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Continuer avec ${provider.label}',
    child: Semantics(
      button: true,
      label: 'Continuer avec ${provider.label}',
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: switch (provider) {
                SocialProvider.google => const _GoogleLogo(),
                SocialProvider.facebook => const _FacebookLogo(),
              },
            ),
          ),
        ),
      ),
    ),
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
