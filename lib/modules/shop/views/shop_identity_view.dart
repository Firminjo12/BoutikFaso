import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/shop_controller.dart';
import '../models/shop_application.dart';
import '../widgets/shop_widgets.dart';

/// Étape 2 : numéro, nom et photos recto verso de la CNIB.
class ShopIdentityView extends StatefulWidget {
  const ShopIdentityView({super.key});

  @override
  State<ShopIdentityView> createState() => _ShopIdentityViewState();
}

class _ShopIdentityViewState extends State<ShopIdentityView> {
  final _shop = Get.find<ShopController>();
  late final ShopApplication _draft = _shop.application.value;
  late final _number = TextEditingController(text: _draft.cnibNumber);
  late final _fullName = TextEditingController(text: _draft.cnibName);
  late Uint8List? _recto = _draft.recto;
  late Uint8List? _verso = _draft.verso;
  String? _numberError;
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _fullName.dispose();
    super.dispose();
  }

  bool get _complete =>
      _number.text.trim().isNotEmpty &&
      _fullName.text.trim().isNotEmpty &&
      _recto != null &&
      _verso != null;

  Future<void> _continue() async {
    final error = ShopRules.cnibNumber(_number.text);
    setState(() => _numberError = error);
    if (error != null) return;
    setState(() => _saving = true);
    await _shop.saveIdentity(
      number: _number.text,
      fullName: _fullName.text,
      recto: _recto,
      verso: _verso,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (Get.arguments == 'review') {
      Get.back<void>();
    } else {
      Get.toNamed<void>(AppRoutes.shopReview);
    }
  }

  Future<void> _pick(bool recto) async {
    final photo = await pickShopPhoto(identity: true);
    if (photo == null || !mounted) return;
    setState(() => recto ? _recto = photo : _verso = photo);
  }

  @override
  Widget build(BuildContext context) => ShopStepScaffold(
    step: 2,
    stepLabel: 'Votre CNIB',
    buttonLabel: 'Continuer',
    busy: _saving,
    onPressed: _complete ? _continue : null,
    children: [
      const StepIntro(
        title: 'Vérifions votre identité',
        subtitle:
            'Votre CNIB confirme que vous êtes bien responsable de cette '
            'boutique.',
      ),
      LabeledField(
        label: 'Numéro de CNIB *',
        child: TextField(
          controller: _number,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() => _numberError = null),
          decoration: InputDecoration(
            hintText: 'Numéro inscrit sur la carte',
            errorText: _numberError,
          ),
        ),
      ),
      const SizedBox(height: 16),
      LabeledField(
        label: 'Nom complet, tel qu’écrit sur la carte *',
        child: TextField(
          controller: _fullName,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: IdentityPhotoTile(
              label: 'CNIB · recto',
              photo: _recto,
              onPick: () => _pick(true),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: IdentityPhotoTile(
              label: 'CNIB · verso',
              photo: _verso,
              onPick: () => _pick(false),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Carte entière dans le cadre · bien éclairée, sans reflet · texte '
        'lisible',
        style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.45),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Vos documents sont chiffrés et ne sont consultés que par '
                'l’équipe de vérification. Ils ne restent pas sur votre '
                'téléphone après l’envoi.',
                style: TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
