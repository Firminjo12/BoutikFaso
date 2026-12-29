import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/services/social_auth.dart';
import '../../auth/widgets/auth_page_frame.dart';
import '../../auth/widgets/social_sign_in.dart';
import '../../shop/models/shop_application.dart';

/// « Ma boutique » : nom et adresse affichés sur l’accueil et les reçus.
Future<void> openShopDialog() =>
    Get.dialog<void>(const MockupDialog(children: [_ShopForm()]));

/// « Mon compte » : nom, téléphone de connexion et mot de passe.
Future<void> openAccountDialog() =>
    Get.dialog<void>(const MockupDialog(children: [_AccountForm()]));

/// « Préférences » : réglages proposés pour l’instant.
Future<void> openPreferencesDialog() => Get.dialog<void>(
  MockupDialog(
    children: [
      const _Title('Préférences'),
      const InfoTileRow(label: 'Langue', value: 'Français'),
      const InfoTileRow(label: 'Devise', value: 'Franc CFA (FCFA)'),
      const SizedBox(height: 8),
      Text(
        'Seuls le français et le franc CFA sont proposés pour l’instant.',
        style: Theme.of(Get.context!).textTheme.bodySmall,
      ),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: () => Get.back<void>(),
        child: const Text('Fermer'),
      ),
    ],
  ),
);

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// Ligne libellé / valeur des fenêtres de réglages.
class InfoTileRow extends StatelessWidget {
  const InfoTileRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: AppColors.muted)),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

/// Formulaire commun : champs, erreur, Enregistrer / Annuler.
class _SettingsForm extends StatelessWidget {
  const _SettingsForm({
    required this.formKey,
    required this.title,
    required this.fields,
    required this.error,
    required this.busy,
    required this.onSave,
  });

  final GlobalKey<FormState> formKey;
  final String title;
  final List<Widget> fields;
  final String? error;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title),
        for (final field in fields) ...[field, const SizedBox(height: 16)],
        if (error != null) ...[
          AppNotice(
            title: 'Modification impossible',
            message: error!,
            kind: AppNoticeKind.error,
          ),
          const SizedBox(height: 16),
        ],
        FilledButton(
          onPressed: busy ? null : onSave,
          child: const Text('Enregistrer'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy ? null : () => Get.back<void>(),
          child: const Text('Annuler'),
        ),
      ],
    ),
  );
}

Widget _textField(
  String label,
  TextEditingController controller, {
  String? Function(String?)? validator,
  bool obscure = false,
  TextInputType? keyboard,
}) => LabeledField(
  label: label,
  child: TextFormField(
    controller: controller,
    obscureText: obscure,
    keyboardType: keyboard,
    validator: validator,
  ),
);

class _ShopForm extends StatefulWidget {
  const _ShopForm();

  @override
  State<_ShopForm> createState() => _ShopFormState();
}

class _ShopFormState extends State<_ShopForm> {
  final _formKey = GlobalKey<FormState>();
  final _remote = Get.find<RemoteDataController>();
  late final _name = TextEditingController(
    text: _remote.activeMerchantName.value,
  );
  late final _address = TextEditingController(
    text: _remote.activeMerchantAddress.value,
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final error = await Get.find<AuthController>().updateShop(
      name: _name.text,
      address: _address.text,
    );
    if (!mounted) return;
    if (error == null) {
      Get.back<void>();
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => _SettingsForm(
    formKey: _formKey,
    title: 'Ma boutique',
    error: _error,
    busy: _busy,
    onSave: _save,
    fields: [
      _textField(
        'Nom de la boutique',
        _name,
        validator: (value) => (value?.trim().length ?? 0) < 2
            ? 'Saisissez le nom de la boutique.'
            : null,
      ),
      _textField('Adresse (ville, quartier)', _address),
    ],
  );
}

class _AccountForm extends StatefulWidget {
  const _AccountForm();

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _formKey = GlobalKey<FormState>();
  final _remote = Get.find<RemoteDataController>();
  late final _name = TextEditingController(text: _remote.activeUserName.value);
  late final _phone = TextEditingController(
    text: _remote.activeUserPhone.value,
  );
  final _current = TextEditingController();

  /// Le serveur exige le mot de passe actuel pour changer de téléphone.
  bool get _phoneChanged =>
      !ApiClient.localOnlyMode &&
      _remote.activeUserPhone.value.isNotEmpty &&
      ShopRules.formatPhone(_phone.text) !=
          ShopRules.formatPhone(_remote.activeUserPhone.value);
  final _next = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in [_name, _phone, _current, _next]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final error = await Get.find<AuthController>().updateAccount(
      fullName: _name.text,
      phone: _phone.text,
      currentPassword: _current.text,
      newPassword: _next.text,
    );
    if (!mounted) return;
    if (error == null) {
      Get.back<void>();
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => _SettingsForm(
    formKey: _formKey,
    title: 'Mon compte',
    error: _error,
    busy: _busy,
    onSave: _save,
    fields: [
      _textField(
        'Nom complet',
        _name,
        validator: (value) =>
            (value?.trim().length ?? 0) < 2 ? 'Saisissez votre nom.' : null,
      ),
      _textField(
        'Téléphone de connexion',
        _phone,
        keyboard: TextInputType.phone,
        validator: (value) {
          final phone = value?.trim() ?? '';
          // Compte ouvert avec un e-mail : le téléphone reste facultatif.
          if (phone.isEmpty && _remote.activeUserPhone.value.isEmpty) {
            return null;
          }
          return phone.length < 5 ? 'Saisissez un téléphone valide.' : null;
        },
      ),
      Text(
        'Changer le mot de passe (facultatif)',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      _textField(
        'Mot de passe actuel',
        _current,
        obscure: true,
        validator: (value) =>
            (_next.text.isNotEmpty || _phoneChanged) && (value?.isEmpty ?? true)
            ? 'Saisissez le mot de passe actuel.'
            : null,
      ),
      _textField(
        'Nouveau mot de passe',
        _next,
        obscure: true,
        validator: (value) =>
            (value?.isNotEmpty ?? false) ? validateNewPassword(value) : null,
      ),
      if (!ApiClient.localOnlyMode &&
          SocialProvider.values.any(SocialAuth.instance.isAvailable))
        const SocialLinks(),
    ],
  );
}

/// Rattache ou retire Google et Facebook. L’effet est immédiat.
class SocialLinks extends StatefulWidget {
  const SocialLinks({super.key});

  @override
  State<SocialLinks> createState() => _SocialLinksState();
}

class _SocialLinksState extends State<SocialLinks> {
  final _auth = Get.find<AuthController>();
  Set<String>? _linked;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _run(() async => null);
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (!_busy) setState(() => _busy = true);
    final error = await action();
    final linked = await _auth.socialProviders();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _linked = linked;
      _error =
          error ??
          (linked == null ? 'Lecture impossible sans Internet.' : null);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Connexion avec Google ou Facebook',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: const TextStyle(color: AppColors.error)),
        ),
      if (_linked case final linked?)
        for (final provider in SocialProvider.values)
          if (linked.contains(provider.name))
            Row(
              children: [
                Expanded(child: Text('${provider.label} · Rattaché')),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() => _auth.unlinkSocial(provider)),
                  child: const Text('Retirer'),
                ),
              ],
            )
          else if (SocialAuth.instance.isAvailable(provider))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SocialButton(
                provider: provider,
                enabled: !_busy,
                onToken: (token) =>
                    _run(() => _auth.linkSocial(provider, token)),
              ),
            ),
    ],
  );
}
