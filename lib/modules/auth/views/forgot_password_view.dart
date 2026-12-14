import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';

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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mot de passe oublié')),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.lock_reset_outlined,
                      color: AppColors.primary,
                      size: 30,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Retrouvons votre accès.',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Saisissez le téléphone associé à votre compte pour recevoir les instructions de réinitialisation.',
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Téléphone du compte',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        hintText: '+226 70 12 34 56',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (value) => (value?.trim().length ?? 0) < 8
                          ? 'Saisissez le numéro associé au compte.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7E5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Une connexion Internet est nécessaire pour réinitialiser le mot de passe.',
                        style: TextStyle(
                          color: Color(0xFF80520A),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        if (!_formKey.currentState!.validate()) return;
                        Get.snackbar(
                          'Réinitialisation indisponible',
                          'Le service de réinitialisation sera activé avec le service de compte.',
                        );
                      },
                      child: const Text('Recevoir les instructions'),
                    ),
                    TextButton(
                      onPressed: () => Get.offNamed<void>(AppRoutes.auth),
                      child: const Text('Retour à la connexion'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
