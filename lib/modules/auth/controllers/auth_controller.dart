import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../shared/bindings/app_data_binding.dart';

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

  Future<void> login({required String phone, required String pin}) =>
      submit(identifier: phone, password: pin);

  Future<void> register({
    required String merchantName,
    required String fullName,
    required String address,
    required String phone,
    required String pin,
    String? email,
    Map<String, dynamic> shopSetup = const {},
  }) async {
    if (busy.value) return;
    busy.value = true;
    errorMessage.value = '';
    _credentials = (phone, pin);
    try {
      if (ApiClient.localOnlyMode) {
        await _startLocalSession(merchantName);
        return;
      }
      final response = await api.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'password': pin,
          if (email != null && email.isNotEmpty) 'email': email,
        },
      );
      await api.saveTokens(response.data!);
      final merchantId = response.data?['active_merchant_id']?.toString();
      if (merchantId == null || merchantId.isEmpty) {
        Get.offAllNamed<void>(AppRoutes.createMerchant);
        return;
      }
      api.selectMerchant(merchantId);
      await _cacheAccountId();
      await _rememberOffline();
      Get.offAllNamed<void>(AppRoutes.home);
    } on DioException catch (error) {
      final detail = error.response?.data is Map
          ? (error.response?.data as Map)['detail']?.toString()
          : null;
      errorMessage.value = detail ?? _networkMessage(error);
    } finally {
      busy.value = false;
    }
  }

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
          Get.offAllNamed<void>(AppRoutes.home);
        }
      }
      return;
    }
    final merchantId = await api.merchantId;
    if (token == null) return;
    if (merchantId == null || merchantId.isEmpty) {
      Get.offAllNamed<void>(AppRoutes.createMerchant);
      return;
    }
    api.selectMerchant(merchantId);
    try {
      final response = await api.dio.get<Map<String, dynamic>>('/me');
      final userId = response.data?['user']?['id']?.toString();
      if (userId != null && userId.isNotEmpty) await api.setAccountId(userId);
      Get.offAllNamed<void>(AppRoutes.home);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await api.clearSession();
        api.selectMerchant('');
        return;
      }
      Get.offAllNamed<void>(AppRoutes.home);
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
      Get.offAllNamed<void>(AppRoutes.home);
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
        await _startLocalSession(
          registering
              ? 'Ma boutique'
              : await api.offlineAccounts.merchantName(identifier),
        );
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
      await api.saveTokens(data);
      final merchantId = data['active_merchant_id']?.toString();
      if (merchantId == null || merchantId.isEmpty) {
        Get.offAllNamed<void>(AppRoutes.createMerchant);
        return;
      }
      api.selectMerchant(merchantId);
      await _cacheAccountId();
      await _rememberOffline();
      Get.offAllNamed<void>(AppRoutes.home);
    } on DioException catch (error) {
      final detail = error.response?.data is Map
          ? (error.response?.data as Map)['detail']?.toString()
          : null;
      errorMessage.value = detail ?? _networkMessage(error);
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

  String _networkMessage(DioException error) => switch (error.type) {
    DioExceptionType.connectionError =>
      'API inaccessible. Vérifiez que ./dev.sh est démarré.',
    DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout =>
      'Le serveur met trop de temps à répondre.',
    _ => 'Vérifiez votre connexion et vos identifiants.',
  };

  Future<void> createMerchant(String name) async {
    final normalizedName = name.trim();
    if (busy.value || normalizedName.length < 2) return;
    busy.value = true;
    try {
      if (ApiClient.localOnlyMode) {
        await _startLocalSession(normalizedName);
        return;
      }
      final response = await api.dio.post<Map<String, dynamic>>(
        '/merchants',
        data: {'name': normalizedName},
      );
      final merchantId = response.data?['id']?.toString();
      if (merchantId == null || merchantId.isEmpty) {
        throw const FormatException('Réponse de boutique invalide.');
      }
      final session = await api.dio.post<Map<String, dynamic>>(
        '/merchants/$merchantId/switch',
      );
      await api.saveTokens(session.data!);
      api.selectMerchant(merchantId);
      await _cacheAccountId();
      await _rememberOffline();
      Get.offAllNamed<void>(AppRoutes.home);
    } on DioException catch (error) {
      final detail = error.response?.data is Map
          ? (error.response?.data as Map)['detail']?.toString()
          : null;
      Get.snackbar(
        'Boutique impossible à créer',
        detail ?? 'Vérifiez votre connexion.',
      );
    } catch (error) {
      Get.snackbar('Boutique impossible à créer', error.toString());
    } finally {
      busy.value = false;
    }
  }

  Future<void> _startLocalSession(String? merchantName) async {
    final cleanName = merchantName?.trim();
    await api.startLocalSession(
      merchantName: cleanName == null || cleanName.isEmpty
          ? 'Ma boutique'
          : cleanName,
    );
    await _rememberOffline();
    if (Get.isRegistered<OfflineSyncService>()) {
      Get.find<OfflineSyncService>().offline.value = false;
    }
    Get.offAllNamed<void>(AppRoutes.home);
  }

  Future<void> logout() async {
    try {
      await api.dio.post<void>('/auth/logout');
    } catch (_) {
      // Révocation serveur best effort; le jeton local doit toujours être effacé.
    }
    await api.clearSession();
    api.selectMerchant('');
    if (Get.isRegistered<RemoteDataController>()) {
      Get.find<RemoteDataController>().clearMemory();
    }
    Get.offAllNamed<void>(AppRoutes.auth);
  }
}
