import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'offline_accounts.dart';

class ApiClient {
  /// Démonstration sans serveur : `./dev.sh --local`. Les tests l’activent dans
  /// `test/flutter_test_config.dart`.
  static bool localOnlyMode = const bool.fromEnvironment('LOCAL_ONLY_MODE');

  ApiClient._() {
    dio = Dio(
      BaseOptions(
        baseUrl: '${_baseUrl.replaceFirst(RegExp(r'/$'), '')}/api/v1',
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: {'Accept': 'application/json'},
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (localOnlyMode) {
            handler.reject(
              DioException.connectionError(
                requestOptions: options,
                reason: 'Mode local actif : aucun serveur API n’est configuré.',
              ),
            );
            return;
          }
          final token = await storage.read(key: _accessKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final refresh = await storage.read(key: _refreshKey);
          if (error.response?.statusCode != 401 ||
              refresh == null ||
              request.extra['didRefresh'] == true ||
              request.path.endsWith('/auth/refresh') ||
              request.path.endsWith('/auth/login') ||
              request.path.contains('/auth/social/')) {
            handler.next(error);
            return;
          }
          try {
            final token = await storage.read(key: _accessKey);
            final sent = request.headers['Authorization'];
            if (token != null && sent != 'Bearer $token') {
              // Un autre appel a déjà renouvelé la session : on rejoue
              // simplement la requête avec le jeton courant.
              handler.resolve(await _replay(request));
              return;
            }
            final refreshed = await _refreshSession(refresh);
            if (!refreshed) {
              handler.next(error);
              return;
            }
            handler.resolve(await _replay(request));
          } on DioException catch (retryError) {
            handler.next(retryError);
          }
        },
      ),
    );
  }

  Future<Response<dynamic>> _replay(RequestOptions request) {
    request.extra['didRefresh'] = true;
    final data = request.data;
    // Un formulaire avec photos ne peut être envoyé qu’une fois.
    if (data is FormData) request.data = data.clone();
    return dio.fetch<dynamic>(request);
  }

  /// Message du serveur, sinon une phrase compréhensible.
  static String messageOf(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['detail'] != null) return data['detail'].toString();
    return error.response == null
        ? 'Serveur injoignable. Vérifiez votre connexion Internet.'
        : 'Le serveur a rencontré une erreur. Réessayez.';
  }

  static const _accessKey = 'boutik_faso.access_token';
  static const _refreshKey = 'boutik_faso.refresh_token';
  static const _merchantKey = 'boutik_faso.active_merchant';
  static const _accountKey = 'boutik_faso.account_id';
  static const _localProfilePrefix = 'boutik_faso.local_profile.';
  static const _storage = FlutterSecureStorage();
  static final ApiClient instance = ApiClient._();
  final FlutterSecureStorage storage = _storage;
  final offlineAccounts = const OfflineAccounts(_storage);
  late final Dio dio;
  Future<bool>? _refreshInFlight;

  static String get _baseUrl {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String get baseUrl => _baseUrl;

  Future<void> saveTokens(Map<String, dynamic> response) async {
    final access = response['access_token'] as String?;
    final refresh = response['refresh_token'] as String?;
    if (access == null || refresh == null) {
      throw const FormatException('Réponse de session invalide.');
    }
    await storage.write(key: _accessKey, value: access);
    await storage.write(key: _refreshKey, value: refresh);
    final merchantId = response['active_merchant_id']?.toString();
    if (merchantId != null) {
      await storage.write(key: _merchantKey, value: merchantId);
    } else {
      await storage.delete(key: _merchantKey);
    }
  }

  Future<String?> get merchantId => storage.read(key: _merchantKey);
  Future<String?> get accountId => storage.read(key: _accountKey);
  Future<String?> get accessToken => storage.read(key: _accessKey);

  /// Renouvelle la session une seule fois même si plusieurs requêtes
  /// reçoivent un 401 en même temps.
  Future<bool> _refreshSession(String refreshToken) {
    final pending = _refreshInFlight;
    if (pending != null) return pending;
    final future = _performRefresh(refreshToken);
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    });
  }

  Future<bool> _performRefresh(
    String refreshToken, {
    bool retryOnRotated = true,
  }) async {
    try {
      final response = await dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
        options: Options(extra: {'skipAuth': true}),
      );
      await saveTokens(response.data!);
      return true;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        // Un autre processus a peut-être déjà fait tourner le jeton.
        final current = await storage.read(key: _refreshKey);
        if (retryOnRotated &&
            current != null &&
            current.isNotEmpty &&
            current != refreshToken) {
          return _performRefresh(current, retryOnRotated: false);
        }
        await clearSession();
      }
      return false;
    }
  }

  Future<void> setMerchantId(String id) =>
      storage.write(key: _merchantKey, value: id);

  Future<void> setAccountId(String id) =>
      storage.write(key: _accountKey, value: id);

  /// Ouvre la session locale d’un compte de l’appareil. Chaque compte a ses
  /// propres identifiants : ses données ne se mélangent pas aux autres.
  Future<void> startLocalSession({
    String accountId = 'local-demo-account',
    String merchantId = 'local-demo-merchant',
    String? merchantName,
  }) async {
    await storage.write(key: _accessKey, value: 'local-demo-session');
    await storage.write(key: _merchantKey, value: merchantId);
    await storage.write(key: _accountKey, value: accountId);
    _activeMerchantId = merchantId;
    if (merchantName != null) {
      await updateLocalProfile({'merchant_name': merchantName});
    }
  }

  /// Profil du compte local : nom, téléphone, boutique et adresse.
  Future<Map<String, String>> localProfile() async {
    final account = await accountId;
    if (account == null || account.isEmpty) return {};
    final raw = await storage.read(key: '$_localProfilePrefix$account');
    if (raw == null || raw.isEmpty) return {};
    try {
      return (jsonDecode(raw) as Map).map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> updateLocalProfile(Map<String, String> changes) async {
    final account = await accountId;
    if (account == null || account.isEmpty) return;
    final profile = {...await localProfile(), ...changes};
    await storage.write(
      key: '$_localProfilePrefix$account',
      value: jsonEncode(profile),
    );
  }

  Future<String?> get localMerchantName async =>
      (await localProfile())['merchant_name'];

  Future<void> clearSession() async {
    _activeMerchantId = null;
    await storage.delete(key: _accessKey);
    await storage.delete(key: _refreshKey);
    await storage.delete(key: _merchantKey);
    await storage.delete(key: _accountKey);
  }

  /// Rouvre la boutique d’un compte vérifié hors ligne. Sans jeton, le serveur
  /// demandera une connexion avant d’accepter les opérations en attente.
  Future<void> resumeOffline(OfflineAccount account) async {
    if (localOnlyMode) {
      await startLocalSession(
        accountId: account.accountId,
        merchantId: account.merchantId,
      );
      return;
    }
    if (await accountId != account.accountId) await clearSession();
    await setAccountId(account.accountId);
    await setMerchantId(account.merchantId);
    selectMerchant(account.merchantId);
  }

  String get merchantPath {
    final id = _activeMerchantId;
    if (id == null) throw StateError('Aucune boutique active.');
    return '/merchants/$id';
  }

  String? _activeMerchantId;

  Future<void> loadMerchantId() async {
    _activeMerchantId = await merchantId;
  }

  void selectMerchant(String id) => _activeMerchantId = id;
}
