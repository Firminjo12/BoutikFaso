import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';

class AuthPageFrame extends StatelessWidget {
  const AuthPageFrame({
    required this.title,
    required this.child,
    this.onRootBack = _openWelcome,
    super.key,
  });

  static void _openWelcome() => Get.offNamed<void>(AppRoutes.welcome);

  final String title;
  final Widget child;

  /// Action de retour quand aucune page précédente n’existe.
  final VoidCallback onRootBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Retour',
        onPressed: () {
          if (Get.key.currentState?.canPop() ?? false) {
            Get.back<void>();
          } else {
            onRootBack();
          }
        },
        icon: const Icon(Icons.arrow_back),
      ),
      title: Text(title),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => Get.snackbar(
            'Connexion requise',
            'Connectez-vous pour consulter les notifications de votre boutique.',
          ),
          icon: const Icon(Icons.notifications_none_outlined),
        ),
        const SizedBox(width: 12),
      ],
    ),
    body: child,
  );
}

/// Contenu défilant des écrans de connexion, aligné en haut comme la maquette.
class AuthPageBody extends StatelessWidget {
  const AuthPageBody({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class AuthHeading extends StatelessWidget {
  const AuthHeading({
    required this.title,
    required this.subtitle,
    this.icon = Icons.storefront_outlined,
    this.subtitleSize = 14,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final double subtitleSize;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: AppColors.primary, size: 24),
      const SizedBox(height: 16),
      Text(
        title,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: AppColors.primaryDark),
      ),
      const SizedBox(height: 16),
      Text(
        subtitle,
        style: TextStyle(
          color: AppColors.muted,
          fontSize: subtitleSize,
          height: 1.4,
        ),
      ),
      const SizedBox(height: 16),
    ],
  );
}

/// Champ mot de passe avec l’œil et le lien « Afficher le mot de passe ».
class AuthPasswordField extends StatefulWidget {
  const AuthPasswordField({
    required this.controller,
    required this.onSubmitted,
    this.focusNode,
    this.isNew = false,
    this.newLabel = 'Mot de passe',
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final FocusNode? focusNode;

  /// Mot de passe à choisir, et non à retrouver.
  final bool isNew;
  final String newLabel;

  @override
  State<AuthPasswordField> createState() => _AuthPasswordFieldState();
}

class _AuthPasswordFieldState extends State<AuthPasswordField> {
  bool _visible = false;

  void _toggle() => setState(() => _visible = !_visible);

  @override
  Widget build(BuildContext context) {
    final icon = _visible
        ? Icons.visibility_off_outlined
        : Icons.visibility_outlined;
    final label = _visible
        ? 'Masquer le mot de passe'
        : 'Afficher le mot de passe';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabeledField(
          label: widget.isNew ? widget.newLabel : 'Mot de passe',
          child: TextFormField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            obscureText: !_visible,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: '••••••••',
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  tooltip: label,
                  onPressed: _toggle,
                  icon: Icon(icon, color: AppColors.primary),
                ),
              ),
            ),
            validator: widget.isNew
                ? validateNewPassword
                : (value) => (value?.isEmpty ?? true)
                      ? 'Saisissez votre mot de passe.'
                      : null,
            onFieldSubmitted: (_) => widget.onSubmitted(),
          ),
        ),
        InkWell(
          onTap: _toggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: AppColors.primary, size: 24),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AuthPrivacyNote extends StatelessWidget {
  const AuthPrivacyNote({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(
      'Vos données commerciales restent privées et protégées.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );
}

/// Bouton blanc sans bordure « Mot de passe oublié ? ».
class ForgotPasswordButton extends StatelessWidget {
  const ForgotPasswordButton({super.key});

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(side: BorderSide.none),
    onPressed: () => Get.toNamed<void>(AppRoutes.forgotPassword),
    child: const Text('Mot de passe oublié ?'),
  );
}

/// Même minimum que le serveur, qui refuse aussi les mots de passe courants.
String? validateNewPassword(String? value) =>
    (value?.length ?? 0) < 8 ? '8 caractères minimum.' : null;

String? validateIdentifier(String? value) =>
    (value?.trim().length ?? 0) < 5 ? 'Saisissez un identifiant valide.' : null;

/// Libellé du bouton principal, remplacé par un indicateur pendant l’envoi.
Widget authButtonChild(String label, {required bool busy}) => busy
    ? const SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      )
    : Text(label);
