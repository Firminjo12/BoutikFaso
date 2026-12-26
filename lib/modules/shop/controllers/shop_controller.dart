import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../products/services/product_image_store.dart';
import '../models/shop_application.dart';

/// État de la boutique du compte et dossier de création (KYC).
///
/// Sans serveur, la décision de l’administrateur est simulée depuis l’accueil.
class ShopController extends GetxService {
  /// `null` tant que le compte n’est pas lu.
  final status = Rxn<ShopStatus>();
  final application = const ShopApplication().obs;
  final submittedAt = Rxn<DateTime>();
  final validatedAt = Rxn<DateTime>();
  final rejectedAt = Rxn<DateTime>();

  /// Motif court (notification) et détaillé (accueil) d’un refus.
  final rejectionTitle = ''.obs;
  final rejectionReason = ''.obs;

  /// Nom ou adresse modifiés depuis la validation : à revérifier, sans
  /// fermer les ventes.
  final changesPending = false.obs;
  final busy = false.obs;

  ApiClient get _api => ApiClient.instance;

  /// Caisse, dettes, clients, dépenses et rapports.
  bool get salesOpen => status.value == ShopStatus.validated;

  /// Produits et stock : ouverts dès l’envoi du dossier.
  bool get catalogueOpen =>
      status.value != null && status.value != ShopStatus.none;

  static const _demoRejectionTitle = 'Verso de la CNIB illisible';
  static const _demoRejectionReason =
      'La photo du verso de la CNIB est illisible. Reprenez-la à la lumière '
      'du jour, sans reflet.';

  Future<String> _draftKey() async =>
      'boutik_faso.shop_application.${await _api.accountId}';

  /// Lit l’état de la boutique et le dossier en cours du compte connecté.
  Future<void> load() async {
    final profile = await _api.localProfile();
    final hasShop =
        (profile['merchant_name'] ?? '').isNotEmpty ||
        (!ApiClient.localOnlyMode &&
            ((await _api.merchantId) ?? '').isNotEmpty);
    // Comptes antérieurs au dossier : leur boutique est déjà ouverte.
    status.value =
        ShopStatus.parse(profile['shop_status']) ??
        (hasShop ? ShopStatus.validated : ShopStatus.none);
    submittedAt.value = DateTime.tryParse(profile['shop_submitted_at'] ?? '');
    validatedAt.value = DateTime.tryParse(profile['shop_validated_at'] ?? '');
    rejectedAt.value = DateTime.tryParse(profile['shop_rejected_at'] ?? '');
    rejectionTitle.value = profile['shop_rejection_title'] ?? '';
    rejectionReason.value = profile['shop_rejection_reason'] ?? '';
    changesPending.value = profile['shop_changes_pending'] == 'true';
    application.value = await _readDraft(profile);
  }

  /// Oublie le compte précédent à la déconnexion.
  void clear() {
    status.value = null;
    application.value = const ShopApplication();
    submittedAt.value = null;
    validatedAt.value = null;
    rejectedAt.value = null;
    rejectionTitle.value = '';
    rejectionReason.value = '';
    changesPending.value = false;
  }

  Future<ShopApplication> _readDraft(Map<String, String> profile) async {
    final key = await _draftKey();
    final raw = await _api.storage.read(key: key);
    var draft = const ShopApplication();
    if (raw != null && raw.isNotEmpty) {
      try {
        draft = ShopApplication.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    final storefront = await _readPhoto(key, 'storefront');
    // Les photos de la CNIB ne sont jamais écrites sur l’appareil : celles
    // d’une version précédente sont effacées (elles saturaient le stockage
    // du navigateur, limité à environ 5 Mo).
    await _safely(() => _api.storage.delete(key: '$key.recto'));
    await _safely(() => _api.storage.delete(key: '$key.verso'));
    // Relecture du même compte : garder les photos déjà choisies.
    final current = key == _loadedKey ? application.value : null;
    _loadedKey = key;
    return draft.copyWith(
      // Préremplis depuis le compte quand le dossier est vide.
      phone: draft.phone.isEmpty
          ? ShopRules.formatPhone(profile['user_phone'] ?? '')
          : null,
      cnibName: draft.cnibName.isEmpty ? profile['user_name'] ?? '' : null,
      storefront: () => storefront,
      recto: () => current?.recto,
      verso: () => current?.verso,
    );
  }

  /// Clé du dossier lu en dernier, pour reconnaître une relecture.
  String? _loadedKey;

  /// Un enregistrement impossible (stockage plein…) ne bloque pas le
  /// dossier : il reste en mémoire jusqu’à l’envoi.
  Future<void> _safely(Future<void> Function() write) async {
    try {
      await write();
    } catch (error) {
      debugPrint('Dossier non enregistré sur l’appareil : $error');
    }
  }

  Future<Uint8List?> _readPhoto(String key, String part) async {
    try {
      final raw = await _api.storage.read(key: '$key.$part');
      if (raw == null || raw.isEmpty) return null;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePhoto(String part, Uint8List? bytes) async {
    final key = '${await _draftKey()}.$part';
    await _safely(
      () => bytes == null
          ? _api.storage.delete(key: key)
          : _api.storage.write(key: key, value: base64Encode(bytes)),
    );
  }

  Future<void> _writeDraft() async {
    final key = await _draftKey();
    await _safely(
      () => _api.storage.write(
        key: key,
        value: jsonEncode(application.value.toJson()),
      ),
    );
  }

  /// Réduit une photo : CNIB lisible (gardée en mémoire seulement),
  /// devanture légère (gardée sur l’appareil, comme les photos de produits).
  Future<Uint8List?> preparePhoto(Uint8List bytes, {bool identity = false}) =>
      ProductImageStore.shrinkImage(bytes, maxSide: identity ? 1000 : 320);

  /// Étape 1 : informations de la boutique.
  Future<void> saveShopInfo({
    required String name,
    required String activity,
    required String phone,
    required String city,
    required String district,
    required String landmark,
    required Uint8List? storefront,
  }) async {
    application.value = application.value.copyWith(
      name: name.trim(),
      activity: activity,
      phone: ShopRules.formatPhone(phone),
      city: city.trim(),
      district: district.trim(),
      landmark: landmark.trim(),
      storefront: () => storefront,
    );
    await _writeDraft();
    await _writePhoto('storefront', storefront);
  }

  /// Étape 2 : CNIB.
  Future<void> saveIdentity({
    required String number,
    required String fullName,
    required Uint8List? recto,
    required Uint8List? verso,
  }) async {
    application.value = application.value.copyWith(
      cnibNumber: number.replaceAll(RegExp(r'\s'), '').toUpperCase(),
      cnibName: fullName.trim(),
      recto: () => recto,
      verso: () => verso,
    );
    // Les photos de la CNIB restent en mémoire : trop lourdes pour le
    // stockage du navigateur, et elles ne doivent pas rester sur l’appareil.
    await _writeDraft();
  }

  bool get _offline =>
      Get.isRegistered<OfflineSyncService>() &&
      Get.find<OfflineSyncService>().offline.value;

  /// Envoie le dossier. Renvoie une erreur, ou `null` une fois envoyé.
  Future<String?> submit() async {
    if (busy.value) return null;
    if (_offline) {
      return 'Il faut Internet pour envoyer votre dossier. Il reste '
          'enregistré sur cet appareil.';
    }
    final draft = application.value;
    if (ShopRules.name(draft.name) != null || !draft.identityComplete) {
      return 'Le dossier est incomplet.';
    }
    busy.value = true;
    try {
      if (!ApiClient.localOnlyMode && ((await _api.merchantId) ?? '').isEmpty) {
        // Pas encore de service de vérification : la boutique est créée sur
        // le serveur et la décision reste simulée sur l’appareil.
        final error = await Get.find<AuthController>().createMerchant(
          draft.name,
        );
        if (error != null) return error;
      }
      final now = DateTime.now();
      await _api.updateLocalProfile({
        'merchant_name': draft.name,
        'merchant_address': draft.address,
        'merchant_activity': draft.activity,
        'merchant_phone': draft.phone,
        'merchant_landmark': draft.landmark,
        'cnib_name': draft.cnibName,
        'shop_status': ShopStatus.pending.name,
        'shop_submitted_at': now.toIso8601String(),
        'shop_rejected_at': '',
        'shop_rejection_title': '',
        'shop_rejection_reason': '',
      });
      final accountId = await _api.accountId;
      if (accountId != null) {
        await _api.offlineAccounts.renameMerchant(accountId, draft.name);
      }
      // Les photos de la CNIB ne restent pas sur l’appareil après l’envoi.
      application.value = draft.copyWith(recto: () => null, verso: () => null);
      status.value = ShopStatus.pending;
      submittedAt.value = now;
      rejectedAt.value = null;
      rejectionTitle.value = '';
      rejectionReason.value = '';
      _showShop(draft);
      Get.offAllNamed<void>(AppRoutes.shopSubmitted);
      return null;
    } finally {
      busy.value = false;
    }
  }

  void _showShop(ShopApplication draft) {
    if (!Get.isRegistered<RemoteDataController>()) return;
    Get.find<RemoteDataController>()
      ..activeMerchantName.value = draft.name
      ..activeMerchantAddress.value = draft.address;
  }

  /// Démonstration : l’administrateur valide la boutique.
  Future<void> simulateValidation() async {
    final now = DateTime.now();
    final wasValidated = status.value == ShopStatus.validated;
    await _api.updateLocalProfile({
      'shop_status': ShopStatus.validated.name,
      'shop_validated_at': now.toIso8601String(),
      'shop_changes_pending': 'false',
    });
    status.value = ShopStatus.validated;
    validatedAt.value = now;
    changesPending.value = false;
    if (!wasValidated) Get.offAllNamed<void>(AppRoutes.shopValidated);
  }

  /// Démonstration : l’administrateur refuse le dossier.
  Future<void> simulateRejection() async {
    final now = DateTime.now();
    await _api.updateLocalProfile({
      'shop_status': ShopStatus.rejected.name,
      'shop_rejected_at': now.toIso8601String(),
      'shop_rejection_title': _demoRejectionTitle,
      'shop_rejection_reason': _demoRejectionReason,
    });
    status.value = ShopStatus.rejected;
    rejectedAt.value = now;
    rejectionTitle.value = _demoRejectionTitle;
    rejectionReason.value = _demoRejectionReason;
    Get.offAllNamed<void>(AppRoutes.home);
  }

  /// Nom ou adresse modifiés : la boutique repasse en vérification.
  Future<void> markChanged() async {
    if (status.value != ShopStatus.validated) return;
    await _api.updateLocalProfile({'shop_changes_pending': 'true'});
    changesPending.value = true;
  }
}
