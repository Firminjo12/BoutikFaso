import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/shop_controller.dart';
import '../models/shop_application.dart';
import '../widgets/shop_widgets.dart';

/// Étape 1 : nom, activité, téléphone et adresse de la boutique.
class ShopInfoView extends StatefulWidget {
  const ShopInfoView({super.key});

  /// Argument passé par le récapitulatif : revenir y après la correction.
  static const fromReview = 'review';

  @override
  State<ShopInfoView> createState() => _ShopInfoViewState();
}

class _ShopInfoViewState extends State<ShopInfoView> {
  final _shop = Get.find<ShopController>();
  late final ShopApplication _draft = _shop.application.value;
  late final _name = TextEditingController(text: _draft.name);
  late final _phone = TextEditingController(text: _draft.phone);
  late final _city = TextEditingController(text: _draft.city);
  late final _district = TextEditingController(text: _draft.district);
  late final _landmark = TextEditingController(text: _draft.landmark);
  late final _activity = TextEditingController(text: _draft.activity);
  final _activityFocus = FocusNode();
  late Uint8List? _storefront = _draft.storefront;

  /// Erreurs affichées après un premier « Continuer ».
  Map<String, String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _activity,
      _phone,
      _city,
      _district,
      _landmark,
    ]) {
      controller.dispose();
    }
    _activityFocus.dispose();
    super.dispose();
  }

  Map<String, String> _check() => {
    'name': ?ShopRules.name(_name.text),
    'activity': ?ShopRules.required(
      _activity.text,
      'Saisissez votre type d’activité.',
    ),
    'phone': ?ShopRules.phone(_phone.text),
    'city': ?ShopRules.required(_city.text, 'Saisissez la ville.'),
    'district': ?ShopRules.required(_district.text, 'Saisissez le quartier.'),
  };

  Future<void> _continue() async {
    final errors = _check();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    await _shop.saveShopInfo(
      name: _name.text,
      activity: ShopRules.cleanActivity(_activity.text),
      phone: _phone.text,
      city: _city.text,
      district: _district.text,
      landmark: _landmark.text,
      storefront: _storefront,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (Get.arguments == ShopInfoView.fromReview) {
      Get.back<void>();
    } else {
      Get.toNamed<void>(AppRoutes.shopIdentity);
    }
  }

  /// Une fois l’erreur affichée, elle se met à jour pendant la saisie.
  void _recheck() {
    if (_errors.isNotEmpty) setState(() => _errors = _check());
  }

  @override
  Widget build(BuildContext context) => ShopStepScaffold(
    step: 1,
    stepLabel: 'Votre boutique',
    buttonLabel: 'Continuer',
    busy: _saving,
    onPressed: _continue,
    children: [
      if (_errors.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.errorTint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            _errors.length == 1
                ? '1 information à corriger'
                : '${_errors.length} informations à corriger',
            style: const TextStyle(
              color: Color(0xFFB91C1C),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
      _field(
        'Nom de la boutique *',
        _name,
        'name',
        hint: 'Ex. Boutique Wend Panga',
      ),
      _activityField(),
      _field(
        'Téléphone de la boutique *',
        _phone,
        'phone',
        hint: '+226 70 00 00 00',
        keyboard: TextInputType.phone,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field('Ville *', _city, 'city')),
          const SizedBox(width: 12),
          Expanded(child: _field('Quartier *', _district, 'district')),
        ],
      ),
      _field('Repère ou adresse', _landmark, null, hint: 'Ex. Près du marché'),
      const _OptionalLabel('Photo de la devanture'),
      const SizedBox(height: 8),
      _storefrontPicker(),
    ],
  );

  Widget _field(
    String label,
    TextEditingController controller,
    String? key, {
    String hint = '',
    TextInputType keyboard = TextInputType.text,
  }) {
    final error = key == null ? null : _errors[key];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LabeledField(
        label: label,
        child: TextField(
          controller: controller,
          keyboardType: keyboard,
          textCapitalization: keyboard == TextInputType.phone
              ? TextCapitalization.none
              : TextCapitalization.sentences,
          onChanged: (_) => _recheck(),
          decoration: _decoration(hint, error),
        ),
      ),
    );
  }

  static InputDecoration _decoration(String hint, String? error) =>
      InputDecoration(
        hintText: hint,
        errorText: error,
        errorMaxLines: 2,
        errorStyle: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12),
        errorBorder: _errorBorder,
        focusedErrorBorder: _errorBorder,
      );

  /// Saisie libre, avec des exemples pour écrire les activités pareil.
  Widget _activityField() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: LabeledField(
      label: 'Type d’activité *',
      child: LayoutBuilder(
        builder: (context, constraints) => RawAutocomplete<String>(
          textEditingController: _activity,
          focusNode: _activityFocus,
          optionsBuilder: (value) => ShopRules.activitySuggestions(value.text),
          onSelected: (_) {
            _activityFocus.unfocus();
            _recheck();
          },
          fieldViewBuilder: (context, controller, focusNode, _) => TextField(
            controller: controller,
            focusNode: focusNode,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(ShopRules.activityMaxLength),
            ],
            onChanged: (_) => _recheck(),
            decoration: _decoration(
              'Ex. Restaurant, quincaillerie, couture',
              _errors['activity'],
            ),
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: 220,
                  maxWidth: constraints.maxWidth,
                ),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      ListTile(
                        dense: true,
                        title: Text(option),
                        onTap: () => onSelected(option),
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

  static final _errorBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.error),
  );

  Widget _storefrontPicker() {
    final photo = _storefront;
    Future<void> pick() async {
      final picked = await pickShopPhoto();
      if (picked != null && mounted) setState(() => _storefront = picked);
    }

    if (photo == null) {
      return DashedBox(
        onTap: pick,
        child: const SizedBox(
          height: 86,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.photo_camera_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              SizedBox(height: 8),
              Text(
                'Ajouter une photo',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(photo, height: 140, fit: BoxFit.cover),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: pick, child: const Text('Changer')),
            TextButton(
              onPressed: () => setState(() => _storefront = null),
              child: const Text(
                'Retirer',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Libellé suivi de « (facultatif) » en gris.
class _OptionalLabel extends StatelessWidget {
  const _OptionalLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: label,
      children: const [
        TextSpan(
          text: ' (facultatif)',
          style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w400),
        ),
      ],
    ),
    style: const TextStyle(
      color: AppColors.text,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );
}
