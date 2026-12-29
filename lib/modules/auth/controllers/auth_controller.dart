import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/offline_accounts.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../shared/bindings/app_data_binding.dart';
import '../../shop/controllers/shop_controller.dart';
import '../services/social_auth.dart';
import '../widgets/social_sign_in.dart';

class AuthController extends GetxController {
  final api = ApiClient.instance;
  final busy = false.obs;
  final isRegister = false.obs;
  final errorMessage = ''.obs;
  final offlineError = ''.obs;

  /// Dernière tentative bloquée faute d’Internet : propose la connexion
  /// hors ligne.
  final noInternet = false.obs;

  /// Pas d’Internet : échec réseau à la connexion, ou appareil hors ligne.
  bool get showOfflineAccess =>
      noInternet.value ||
      (Get.isRegistered<OfflineSyncService>() &&
          Get.find<OfflineSyncService>().offline.value);

  static const _wrongCredentials =
      'Le téléphone ou le mot de passe est incorrect. Vérifiez puis réessayez.';

  /// Gardés en mémoire le temps d’ouvrir ou de créer la boutique.
  (String, String)? _credentials;

  RxBool get isBusy => busy;

  ShopController get _shop => Get.isRegistered<ShopController>()
      ? Get.find<ShopController>()
      : Get.put<ShopController>(ShopController(), permanent: true);

  /// Ouvre l’accueil une fois l’état de la boutique connu : la navigation en
  /// dépend.
  Future<void> _goHome() async {
    await _shop.load();
    Get.offAllNamed<void>(AppRoutes.home);
  }

  Future<void> login({required String phone, required String pin}) =>
      submit(identifier: phone, password: pin);

  @override
  void onInit() {
    super.onInit();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final token = await api.accessToken;
    if (ApiClient.localOnlyMode) {
      if (token != null && token.isNotEmpty) {
        final merchantId = await api.merchantId;
        if (merchantId != null && merchantId.isNotEmpty) {
          api.selectMerchant(merchantId);
          await _goHome();
        }
      }
      return;
    }
    final merchantId = await api.merchantId;
    if (token == null) return;
    if (merchantId != null && merchantId.isNotEmpty) {
      api.selectMerchant(merchantId);
    }
    try {
      final response = await api.dio.get<Map<String, dynamic>>('/me');
      final userId = response.data?['user']?['id']?.toString();
      if (userId != null && userId.isNotEmpty) await api.setAccountId(userId);
      await _goHome();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await api.clearSession();
        api.selectMerchant('');
        return;
      }
      await _goHome();
    }
  }

  /// Ouvre la boutique sans Internet, après vérification du mot de passe.
  Future<void> resumeOffline({
    required String identifier,
    required String password,
  }) async {
    if (busy.value) return;
    busy.value = true;
    offlineError.value = '';
    try {
      final accounts = api.offlineAccounts;
      if (await accounts.isEmpty) {
        offlineError.value =
            'Aucun compte n’est activé sur cet appareil. Connectez-vous une '
            'première fois avec Internet.';
        return;
      }
      final account = await accounts.verify(identifier, password);
      if (account == null) {
        offlineError.value = _wrongCredentials;
        return;
      }
      await api.resumeOffline(account);
      AppDataBinding().dependencies();
      Get.find<OfflineSyncService>().offline.value = true;
      await _goHome();
    } finally {
      busy.value = false;
    }
  }

  /// Active la connexion hors ligne du compte qui vient d’ouvrir sa boutique.
  Future<void> _rememberOffline() async {
    final credentials = _credentials;
    _credentials = null;
    final accountId = await api.accountId;
    final merchantId = await api.merchantId;
    if (credentials == null || accountId == null || merchantId == null) return;
    final (identifier, password) = credentials;
    await api.offlineAccounts.remember(
      identifier: identifier,
      password: password,
      account: (
        accountId: accountId,
        merchantId: merchantId,
        merchantName: await api.localMerchantName ?? '',
      ),
    );
  }

  Future<void> _cacheAccountId() async {
    try {
      final response = await api.dio.get<Map<String, dynamic>>('/me');
      final userId = response.data?['user']?['id']?.toString();
      if (userId != null && userId.isNotEmpty) await api.setAccountId(userId);
    } on DioException {
      // Le compte sera identifié à la prochaine synchronisation.
    }
  }

  Future<void> submit({
    required String identifier,
    required String password,
    String fullName = '',
  }) async {
    if (busy.value) return;
    final registering = isRegister.value;
    errorMessage.value = '';
    noInternet.value = false;
    busy.value = true;
    _credentials = (identifier, password);
    try {
      if (ApiClient.localOnlyMode) {
        if (registering) {
          await _registerLocal(
            identifier: identifier,
            password: password,
            fullName: fullName,
          );
        } else {
          await _loginLocal(identifier, password);
        }
        return;
      }
      late final Map<String, dynamic> data;
      if (registering) {
        final value = identifier.trim();
        final isEmail = value.contains('@');
        data = (await api.dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'full_name': fullName.trim(),
            if (isEmail) 'email': value else 'phone': value,
            'password': password,
          },
        )).data!;
      } else {
        data = (await api.dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {'username': identifier.trim(), 'password': password},
          options: Options(contentType: Headers.formUrlEncodedContentType),
        )).data!;
      }
      await _openSession(data);
    } on DioException catch (error) {
      errorMessage.value = ApiClient.messageOf(error);
      noInternet.value =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout;
      // Mot de passe changé depuis : l’ancien ne doit plus ouvrir la boutique.
      if (!registering &&
          error.response?.statusCode == 401 &&
          await api.offlineAccounts.verify(identifier, password) != null) {
        await api.offlineAccounts.forget(identifier);
      }
    } catch (error) {
      errorMessage.value = error.toString();
    } finally {
      busy.value = false;
    }
  }

  Future<void> _openSession(Map<String, dynamic> data) async {
    await api.saveTokens(data);
    final merchantId = data['active_merchant_id']?.toString();
    await _cacheAccountId();
    if (merchantId != null && merchantId.isNotEmpty) {
      api.selectMerchant(merchantId);
      await _rememberOffline();
    }
    // Sans boutique, l’accueil propose « Créer ma boutique ».
    isRegister.value = false;
    await _goHome();
  }

  /// Ouvre la session, ou crée le compte, avec un jeton Google ou Facebook.
  Future<void> socialSignIn(SocialProvider provider, SocialToken token) async {
    if (busy.value) return;
    busy.value = true;
    errorMessage.value = '';
    noInternet.value = false;
    // Pas de mot de passe : ce compte n’a pas de connexion hors ligne.
    _credentials = null;
    String? phone;
    try {
      while (true) {
        try {
          final response = await api.dio.post<Map<String, dynamic>>(
            '/auth/social/${provider.name}',
            data: {...token, 'phone': ?phone},
          );
          await _openSession(response.data!);
          return;
        } on DioException catch (error) {
          final details = error.response?.data;
          final code = details is Map ? details['code'] : null;
          final status = error.response?.statusCode;
          final refused = phone != null && (status == 400 || status == 409);
          if (code != 'phone_required' && !refused) rethrow;
          phone = await askSocialPhone(
            error: refused ? ApiClient.messageOf(error) : null,
          );
          if (phone == null) return;
        }
      }
    } on DioException catch (error) {
      errorMessage.value = ApiClient.messageOf(error);
      noInternet.value =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout;
    } catch (_) {
      errorMessage.value = 'La connexion a échoué. Réessayez.';
    } finally {
      busy.value = false;
    }
  }

  /// Services rattachés au compte, ou `null` s’ils n’ont pas pu être lus.
  Future<Set<String>?> socialProviders() async {
    try {
      final response = await api.dio.get<Map<String, dynamic>>('/me/social');
      return {...(response.data!['providers'] as List).cast<String>()};
    } on DioException {
      return null;
    }
  }

  /// Rattache un service au compte. Renvoie une erreur ou `null`.
  Future<String?> linkSocial(SocialProvider provider, SocialToken token) =>
      _call(
        () => api.dio.post<void>('/me/social/${provider.name}', data: token),
      );

  Future<String?> unlinkSocial(SocialProvider provider) =>
      _call(() => api.dio.delete<void>('/me/social/${provider.name}'));

  /// Crée la boutique sur le serveur à l’envoi du dossier. Renvoie une
  /// erreur, ou `null` une fois la boutique ouverte dans la session.
  Future<String?> createMerchant(String name) async {
    try {
      // Un envoi interrompu a pu déjà créer la boutique : ne pas la doubler.
      final owned = (await api.dio.get<List<dynamic>>('/me/merchants')).data
          ?.firstWhereOrNull((row) => (row as Map)['role'] == 'owner');
      var merchantId = (owned as Map?)?['merchant']?['id']?.toString();
      if (merchantId == null) {
        final response = await api.dio.post<Map<String, dynamic>>(
          '/merchants',
          data: {'name': name.trim()},
        );
        merchantId = response.data?['id']?.toString();
      }
      if (merchantId == null || merchantId.isEmpty) {
        return 'Réponse du serveur invalide. Réessayez.';
      }
      final session = await api.dio.post<Map<String, dynamic>>(
        '/merchants/$merchantId/switch',
      );
      await api.saveTokens(session.data!);
      await api.setMerchantId(merchantId);
      api.selectMerchant(merchantId);
      await _cacheAccountId();
      await _rememberOffline();
      return null;
    } on DioException catch (error) {
      return ApiClient.messageOf(error);
    }
  }

  /// Crée un compte propre à cet appareil : ses données sont séparées de
  /// celles des autres comptes.
  Future<void> _registerLocal({
    required String identifier,
    required String password,
    required String fullName,
  }) async {
    _credentials = null;
    final accounts = api.offlineAccounts;
    if (await accounts.exists(identifier)) {
      errorMessage.value =
          'Un compte existe déjà avec ce téléphone. Connectez-vous.';
      return;
    }
    final accountId = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final merchantId = '$accountId-shop';
    await api.startLocalSession(accountId: accountId, merchantId: merchantId);
    await api.updateLocalProfile({
      'user_name': fullName.trim(),
      'user_phone': identifier.trim(),
      'merchant_name': '',
      'shop_status': 'none',
    });
    await accounts.remember(
      identifier: identifier,
      password: password,
      account: (accountId: accountId, merchantId: merchantId, merchantName: ''),
    );
    // Pas encore de boutique : l’accueil propose de la créer.
    await _openLocalShop();
  }

  /// Ouvre la boutique d’un compte de l’appareil, mot de passe vérifié.
  Future<void> _loginLocal(String identifier, String password) async {
    _credentials = null;
    final account = await api.offlineAccounts.verify(identifier, password);
    if (account == null) {
      errorMessage.value = _wrongCredentials;
      return;
    }
    await api.startLocalSession(
      accountId: account.accountId,
      merchantId: account.merchantId,
    );
    final profile = await api.localProfile();
    await api.updateLocalProfile({
      if ((profile['merchant_name'] ?? '').isEmpty)
        'merchant_name': account.merchantName,
      if ((profile['user_phone'] ?? '').isEmpty)
        'user_phone': identifier.trim(),
    });
    await _openLocalShop();
  }

  Future<void> _renameLocalMerchant(String name) async {
    await api.updateLocalProfile({'merchant_name': name});
    final accountId = await api.accountId;
    if (accountId != null) {
      await api.offlineAccounts.renameMerchant(accountId, name);
    }
  }

  /// Modifie le nom et l’adresse de la boutique. Renvoie une erreur ou `null`.
  Future<String?> updateShop({
    required String name,
    required String address,
  }) async {
    if (!ApiClient.localOnlyMode) {
      try {
        await api.dio.patch<void>(
          api.merchantPath,
          data: {'name': name.trim(), 'address': address.trim()},
        );
      } on DioException catch (error) {
        return ApiClient.messageOf(error);
      }
      final accountId = await api.accountId;
      if (accountId != null) {
        await api.offlineAccounts.renameMerchant(accountId, name.trim());
      }
      await Get.find<RemoteDataController>().loadFromServer();
      return null;
    }
    final cleanName = name.trim();
    final remote = Get.find<RemoteDataController>();
    final changed =
        cleanName != remote.activeMerchantName.value ||
        address.trim() != remote.activeMerchantAddress.value;
    await _renameLocalMerchant(cleanName);
    await api.updateLocalProfile({'merchant_address': address.trim()});
    // Une boutique validée dont le nom ou l’adresse change est revérifiée.
    if (changed) await _shop.markChanged();
    remote.activeMerchantName.value = cleanName;
    remote.activeMerchantAddress.value = address.trim();
    return null;
  }

  /// Modifie le nom, le téléphone et, si demandé, le mot de passe du compte.
  /// Renvoie une erreur ou `null`.
  Future<String?> updateAccount({
    required String fullName,
    required String phone,
    String currentPassword = '',
    String newPassword = '',
  }) async {
    if (!ApiClient.localOnlyMode) {
      return _updateServerAccount(
        fullName.trim(),
        phone.trim(),
        currentPassword,
        newPassword,
      );
    }
    final accounts = api.offlineAccounts;
    final profile = await api.localProfile();
    final oldPhone = profile['user_phone'] ?? '';
    final newPhone = phone.trim();
    OfflineAccount? account;
    if (newPassword.isNotEmpty) {
      account = await accounts.verify(oldPhone, currentPassword);
      if (account == null) return 'Le mot de passe actuel est incorrect.';
    }
    if (!await accounts.changeIdentifier(oldPhone, newPhone)) {
      return 'Ce téléphone est déjà utilisé par un autre compte.';
    }
    if (account != null) {
      await accounts.remember(
        identifier: newPhone,
        password: newPassword,
        account: account,
      );
    }
    await api.updateLocalProfile({
      'user_name': fullName.trim(),
      'user_phone': newPhone,
    });
    final remote = Get.find<RemoteDataController>();
    remote.activeUserName.value = fullName.trim();
    remote.activeUserPhone.value = newPhone;
    return null;
  }

  Future<String?> _updateServerAccount(
    String fullName,
    String phone,
    String currentPassword,
    String newPassword,
  ) async {
    final remote = Get.find<RemoteDataController>();
    final oldPhone = remote.activeUserPhone.value;
    final Map<String, dynamic> user;
    try {
      final response = await api.dio.patch<Map<String, dynamic>>(
        '/me',
        data: {
          'full_name': fullName,
          if (phone.isNotEmpty) 'phone': phone,
          if (currentPassword.isNotEmpty) 'current_password': currentPassword,
          if (newPassword.isNotEmpty) 'password': newPassword,
        },
      );
      user = (response.data!['user'] as Map).cast<String, dynamic>();
    } on DioException catch (error) {
      return ApiClient.messageOf(error);
    }
    final newPhone = (user['phone'] ?? '').toString();
    // La connexion hors ligne suit le téléphone et le mot de passe.
    final accounts = api.offlineAccounts;
    final accountId = await api.accountId;
    final merchantId = await api.merchantId;
    if (newPassword.isNotEmpty && accountId != null) {
      await accounts.forgetAccount(accountId);
      if (merchantId != null) {
        await accounts.remember(
          identifier: newPhone.isEmpty ? '${user['email']}' : newPhone,
          password: newPassword,
          account: (
            accountId: accountId,
            merchantId: merchantId,
            merchantName: remote.activeMerchantName.value,
          ),
        );
      }
    } else if (oldPhone.isNotEmpty && newPhone != oldPhone) {
      await accounts.changeIdentifier(oldPhone, newPhone);
    }
    await remote.loadFromServer();
    return null;
  }

  /// Demande un code de réinitialisation. Renvoie une erreur ou `null`.
  Future<String?> requestPasswordCode(String identifier) =>
      _resetCall('/auth/password/forgot', {'identifier': identifier.trim()});

  /// Choisit un nouveau mot de passe avec le code reçu.
  Future<String?> resetPassword({
    required String identifier,
    required String code,
    required String password,
  }) async {
    final error = await _resetCall('/auth/password/reset', {
      'identifier': identifier.trim(),
      'code': code.trim(),
      'password': password,
    });
    // L’ancien mot de passe ne doit plus ouvrir la boutique hors ligne.
    if (error == null) await api.offlineAccounts.forget(identifier);
    return error;
  }

  Future<String?> _resetCall(String path, Map<String, String> data) =>
      _call(() => api.dio.post<void>(path, data: data));

  Future<String?> _call(Future<void> Function() request) async {
    try {
      await request();
      return null;
    } on DioException catch (error) {
      return ApiClient.messageOf(error);
    }
  }

  Future<void> _openLocalShop() async {
    isRegister.value = false;
    if (Get.isRegistered<OfflineSyncService>()) {
      Get.find<OfflineSyncService>().offline.value = false;
    }
    await _goHome();
  }

  Future<void> logout() async {
    try {
      await api.dio.post<void>('/auth/logout');
    } catch (_) {
      // Révocation serveur best effort; le jeton local doit toujours être effacé.
    }
    await api.clearSession();
    api.selectMerchant('');
    isRegister.value = false;
    errorMessage.value = '';
    if (Get.isRegistered<RemoteDataController>()) {
      Get.find<RemoteDataController>().clearMemory();
    }
    if (Get.isRegistered<ShopController>()) Get.find<ShopController>().clear();
    Get.offAllNamed<void>(AppRoutes.auth);
  }
}
