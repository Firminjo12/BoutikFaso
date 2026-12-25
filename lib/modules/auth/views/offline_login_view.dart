import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_page_frame.dart';

class OfflineLoginView extends StatefulWidget {
  const OfflineLoginView({super.key});

  @override
  State<OfflineLoginView> createState() => _OfflineLoginViewState();
}

class _OfflineLoginViewState extends State<OfflineLoginView> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  late final AuthController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<AuthController>();
    controller.offlineError.value = '';
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    controller.resumeOffline(
      identifier: _identifier.text,
      password: _password.text,
    );
  }

  @override
  Widget build(BuildContext context) => AuthPageFrame(
    title: 'Connexion hors ligne',
    child: Form(
      key: _formKey,
      child: AuthPageBody(
        children: [
          const AuthHeading(
            title: 'Bienvenue sur\nBoutikFaso',
            subtitle: 'Retrouvez votre boutique sur cet appareil.',
          ),
          const AppNotice(
            title: 'Connexion hors ligne',
            message: 'Disponible uniquement pour un compte déjà activé sur cet appareil.',
          ),
          const SizedBox(height: 16),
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
          AuthPasswordField(controller: _password, onSubmitted: _submit),
          Obx(
            () => controller.offlineError.value.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: AppNotice(
                      title: 'Connexion impossible',
                      message: controller.offlineError.value,
                      kind: AppNoticeKind.error,
                    ),
                  ),
          ),
          Obx(
            () => FilledButton(
              onPressed: controller.busy.value ? null : _submit,
              child: authButtonChild(
                'Ouvrir ma boutique hors ligne',
                busy: controller.busy.value,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const ForgotPasswordButton(),
          const AuthPrivacyNote(),
        ],
      ),
    ),
  );
}
