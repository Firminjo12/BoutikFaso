import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_page_frame.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Le code est parti : la page demande le code et le nouveau mot de passe.
  bool _codeSent = false;

  @override
  void dispose() {
    for (final controller in [_phone, _code, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    if (ApiClient.localOnlyMode) {
      Get.snackbar(
        'Réinitialisation indisponible',
        'Le service de réinitialisation sera activé avec le service de compte.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = Get.find<AuthController>();
    final resetting = _codeSent;
    final error = resetting
        ? await auth.resetPassword(
            identifier: _phone.text,
            code: _code.text,
            password: _password.text,
          )
        : await auth.requestPasswordCode(_phone.text);
    if (!mounted) return;
    if (resetting && error == null) {
      Get.offAllNamed<void>(AppRoutes.auth);
      Get.snackbar(
        'Mot de passe modifié',
        'Connectez-vous avec votre nouveau mot de passe.',
      );
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
      if (error == null) _codeSent = true;
    });
  }

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'Mot de passe oublié',
    child: Form(
      key: _formKey,
      child: AuthPageBody(
        children: [
          const AuthHeading(
            icon: Icons.visibility_outlined,
            title: 'Retrouvons votre accès.',
            subtitle: 'Saisissez le téléphone associé à votre compte pour recevoir les instructions de réinitialisation.',
            subtitleSize: 16,
          ),
          LabeledField(
            label: 'Téléphone du compte',
            child: TextFormField(
              controller: _phone,
              readOnly: _codeSent,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: '+226 70 12 34 56'),
              validator: (value) => (value?.trim().length ?? 0) < 8
                  ? 'Saisissez le numéro associé au compte.'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 16),
          if (_codeSent) ...[
            const AppNotice(
              kind: AppNoticeKind.success,
              title: 'Code envoyé',
              message:
                  'Si ce compte existe, il vient de recevoir un code à '
                  '6 chiffres, valable 15 minutes.',
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Code reçu',
              child: TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                validator: (value) =>
                    RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Saisissez les 6 chiffres du code.',
              ),
            ),
            const SizedBox(height: 16),
            AuthPasswordField(
              controller: _password,
              isNew: true,
              newLabel: 'Nouveau mot de passe',
              onSubmitted: _submit,
            ),
          ] else ...[
            const AppNotice(
              title: 'Connexion Internet requise',
              message: 'La réinitialisation n’est pas disponible hors ligne.',
            ),
            const SizedBox(height: 16),
          ],
          if (_error case final error?) ...[
            AppNotice(
              kind: AppNoticeKind.error,
              title: 'Réinitialisation impossible',
              message: error,
            ),
            const SizedBox(height: 16),
          ],
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: authButtonChild(
              _codeSent
                  ? 'Changer le mot de passe'
                  : 'Recevoir les instructions',
              busy: _busy,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Get.offNamed<void>(AppRoutes.auth),
            child: const Text('Retour à la connexion'),
          ),
        ],
      ),
    ),
  );
}
