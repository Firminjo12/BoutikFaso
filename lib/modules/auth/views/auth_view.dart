import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_page_frame.dart';
import '../widgets/social_sign_in.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key});

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  late final AuthController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<AuthController>();
  }

  @override
  void dispose() {
    _name.dispose();
    _identifier.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'Connexion',
    child: Form(
      key: _formKey,
      child: Obx(() {
        final registering = controller.isRegister.value;
        final busy = controller.busy.value;
        final error = controller.errorMessage.value;
        return AuthPageBody(
          children: [
            AuthHeading(
              title: registering
                  ? 'Créer votre compte'
                  : 'Bienvenue sur\nBoutikFaso',
              subtitle: registering
                  ? 'Créez votre accès pour commencer.'
                  : 'Votre journée de commerce commence ici.',
            ),
            if (registering) ...[
              LabeledField(
                label: 'Nom complet',
                child: TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(hintText: 'Votre nom'),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Saisissez votre nom.'
                      : null,
                ),
              ),
              const SizedBox(height: 16),
            ],
            LabeledField(
              label: 'Téléphone ou identifiant',
              child: TextFormField(
                controller: _identifier,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: '+226 70 12 34 56'),
                validator: validateIdentifier,
              ),
            ),
            const SizedBox(height: 16),
            AuthPasswordField(
              controller: _password,
              focusNode: _passwordFocus,
              onSubmitted: () => _submit(registering),
            ),
            if (error.isNotEmpty) ...[
              AppNotice(
                title: 'Connexion impossible',
                message: error,
                kind: AppNoticeKind.error,
              ),
              const SizedBox(height: 16),
            ],
            FilledButton(
              onPressed: busy ? null : () => _submit(registering),
              child: authButtonChild(
                registering ? 'Créer mon compte' : 'Se connecter',
                busy: busy,
              ),
            ),
            SocialSignInButtons(enabled: !busy),
            if (!registering) ...[
              const SizedBox(height: 16),
              const ForgotPasswordButton(),
              const AuthPrivacyNote(),
              if (controller.showOfflineAccess)
                OutlinedButton(
                  onPressed: () => Get.toNamed<void>(AppRoutes.offlineLogin),
                  child: const Text('Voir l’état hors ligne'),
                )
              else if (error.isNotEmpty)
                OutlinedButton(
                  onPressed: _retryPassword,
                  child: const Text('Réessayer avec le bon mot de passe'),
                ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy
                  ? null
                  : () {
                      controller.errorMessage.value = '';
                      controller.isRegister.toggle();
                    },
              child: Text(
                registering ? 'J’ai déjà un compte' : 'Créer un compte',
              ),
            ),
          ],
        );
      }),
    ),
  );

  void _retryPassword() {
    controller.errorMessage.value = '';
    _password.clear();
    _passwordFocus.requestFocus();
  }

  void _submit(bool registering) {
    if (!_formKey.currentState!.validate()) return;
    controller.submit(
      identifier: _identifier.text,
      password: _password.text,
      fullName: _name.text,
    );
  }
}
