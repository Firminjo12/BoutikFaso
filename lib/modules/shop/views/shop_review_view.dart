import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/offline_sync_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/shop_controller.dart';
import '../models/shop_application.dart';
import '../widgets/shop_widgets.dart';
import 'shop_info_view.dart';

/// Étape 3 : récapitulatif, attestation et envoi du dossier.
class ShopReviewView extends StatefulWidget {
  const ShopReviewView({super.key});

  @override
  State<ShopReviewView> createState() => _ShopReviewViewState();
}

class _ShopReviewViewState extends State<ShopReviewView> {
  final _shop = Get.find<ShopController>();
  bool _attested = false;

  Future<void> _send() async {
    final error = await _shop.submit();
    if (error != null) Get.snackbar('Dossier non envoyé', error);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final draft = _shop.application.value;
    // Étape 1 perdue ou incomplète : à refaire avant l’envoi.
    final shopMissing =
        ShopRules.name(draft.name) != null ||
        ShopRules.phone(draft.phone) != null ||
        draft.city.isEmpty ||
        draft.district.isEmpty;
    final offline =
        Get.isRegistered<OfflineSyncService>() &&
        Get.find<OfflineSyncService>().offline.value;
    return ShopStepScaffold(
      step: 3,
      stepLabel: 'Récapitulatif',
      buttonLabel: 'Envoyer pour vérification',
      busy: _shop.busy.value,
      onPressed: _attested && !offline && draft.identityComplete && !shopMissing
          ? _send
          : null,
      children: [
        const StepIntro(
          title: 'Vérifiez avant d’envoyer',
          subtitle: 'Vous pourrez corriger si besoin.',
        ),
        _Section(
          title: 'Votre boutique',
          onEdit: () => Get.toNamed<void>(
            AppRoutes.shopInfo,
            arguments: ShopInfoView.fromReview,
          ),
          rows: [
            ('Nom', draft.name),
            ('Activité', draft.activity),
            ('Téléphone', draft.phone),
            ('Adresse', draft.address),
          ],
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Votre identité',
          onEdit: () => Get.toNamed<void>(
            AppRoutes.shopIdentity,
            arguments: ShopInfoView.fromReview,
          ),
          rows: [('CNIB', draft.cnibNumber), ('Nom', draft.cnibName)],
          footer: Row(
            children: [
              Expanded(child: _Thumbnail('Recto', draft.recto)),
              const SizedBox(width: 10),
              Expanded(child: _Thumbnail('Verso', draft.verso)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _attested = !_attested),
          child: Row(
            children: [
              Checkbox(
                value: _attested,
                onChanged: (value) =>
                    setState(() => _attested = value ?? false),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'J’atteste que ces informations sont exactes.',
                  style: TextStyle(color: AppColors.text, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
        if (shopMissing) ...[
          const SizedBox(height: 12),
          const Text(
            'Complétez les informations de la boutique : touchez « Modifier ».',
            style: TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        if (!draft.identityComplete) ...[
          const SizedBox(height: 12),
          const Text(
            'Ajoutez les photos du recto et du verso de votre CNIB.',
            style: TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        if (offline) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.warningTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  color: AppColors.warningText,
                  size: 20,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connexion requise',
                        style: TextStyle(
                          color: AppColors.warningText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Il faut Internet pour envoyer votre dossier. Il reste '
                        'enregistré sur cet appareil.',
                        style: TextStyle(
                          color: AppColors.warningText,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  });
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.onEdit,
    required this.rows,
    this.footer,
  });

  final String title;
  final VoidCallback onEdit;
  final List<(String, String)> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => ShopCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            InkWell(
              onTap: onEdit,
              child: const Text(
                'Modifier',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppColors.muted, fontSize: 14),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    value.isEmpty ? '—' : value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (footer != null) ...[const SizedBox(height: 12), footer!],
      ],
    ),
  );
}

/// Aperçu d’une photo de la CNIB, légendé « Recto » ou « Verso ».
class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.label, this.photo);

  final String label;
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFFECFDF5),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFBBF7D0)),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (photo != null) Image.memory(photo!, fit: BoxFit.cover),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 10, 7, 5),
            decoration: photo == null
                ? null
                : const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00ECFDF5), Color(0xE6ECFDF5)],
                    ),
                  ),
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
