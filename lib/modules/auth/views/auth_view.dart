import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_page_frame.dart';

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
  late final AuthController controller;
  bool _showPassword = false;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'Connexion',
    showNavigation: true,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Obx(() {
            final registering = controller.isRegister.value;
            return Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    color: AppColors.success,
                    size: 27,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    registering
                        ? 'Créer votre compte'
                        : 'Bienvenue sur\nBoutikFaso',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(color: AppColors.primaryDark, fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    registering
                        ? 'Créez votre accès pour commencer.'
                        : 'Votre journée de commerce commence ici.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 19),
                  if (registering) ...[
                    _fieldLabel('Nom complet'),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(hintText: 'Votre nom'),
                      validator: (value) => (value?.trim().length ?? 0) < 2
                          ? 'Saisissez votre nom.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                  _fieldLabel('Téléphone ou identifiant'),
                  TextFormField(
                    controller: _identifier,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      hintText: '+226 70 12 34 56',
                    ),
                    validator: (value) => (value?.trim().length ?? 0) < 5
                        ? 'Saisissez un identifiant valide.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  _fieldLabel('Mot de passe'),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: 'Votre mot de passe',
                    ),
                    validator: (value) => (value?.length ?? 0) < 6
                        ? '6 caractères minimum.'
                        : null,
                    onFieldSubmitted: (_) => _submit(registering),
                  ),
                  if (!registering) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: Text(
                          _showPassword
                              ? 'Masquer le mot de passe'
                              : 'Afficher le mot de passe',
                        ),
                      ),
                    ),
                  ] else
                    const SizedBox(height: 18),
                  if (controller.errorMessage.value.isNotEmpty) ...[
                    _AuthError(message: controller.errorMessage.value),
                    const SizedBox(height: 12),
                  ],
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: controller.busy.value
                          ? null
                          : () => _submit(registering),
                      child: controller.busy.value
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              registering ? 'Créer mon compte' : 'Se connecter',
                            ),
                    ),
                  ),
                  if (!registering) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () =>
                          Get.toNamed<void>(AppRoutes.forgotPassword),
                      child: const Text('Mot de passe oublié ?'),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Vos données commerciales restent privées et protégées.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          Get.toNamed<void>(AppRoutes.offlineLogin),
                      child: const Text('Voir l’état hors ligne'),
                    ),
                  ],
                  TextButton(
                    onPressed: controller.busy.value
                        ? null
                        : () => controller.isRegister.toggle(),
                    child: Text(
                      registering ? 'J’ai déjà un compte' : 'Créer un compte',
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    ),
  );

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  void _submit(bool registering) {
    if (!_formKey.currentState!.validate()) return;
    controller.submit(
      identifier: _identifier.text,
      password: _password.text,
      fullName: _name.text,
    );
  }
}

class _AuthError extends StatelessWidget {
  const _AuthError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEEEE),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Connexion impossible',
          style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          style: const TextStyle(color: AppColors.error, fontSize: 12),
        ),
      ],
    ),
  );
}
