import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../widgets/auth_page_frame.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Get.snackbar(
      'Réinitialisation indisponible',
      'Le service de réinitialisation sera activé avec le service de compte.',
    );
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
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: '+226 70 12 34 56'),
              validator: (value) => (value?.trim().length ?? 0) < 8
                  ? 'Saisissez le numéro associé au compte.'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 16),
          const AppNotice(
            title: 'Connexion Internet requise',
            message: 'La réinitialisation n’est pas disponible hors ligne.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: const Text('Recevoir les instructions'),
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
