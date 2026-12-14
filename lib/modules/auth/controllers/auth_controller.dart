import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/routes/app_routes.dart';

class AuthController extends GetxController {
  final api = ApiClient.instance;
  final busy = false.obs;
  final isRegister = false.obs;
  final hasOfflineSession = false.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final token = await api.accessToken;
    final merchantId = await api.merchantId;
    hasOfflineSession.value =
        token != null &&
        token.isNotEmpty &&
        merchantId != null &&
        merchantId.isNotEmpty;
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

  Future<bool> checkOfflineSession() async {
    final token = await api.accessToken;
    final merchantId = await api.merchantId;
    final ready =
        token != null &&
        token.isNotEmpty &&
        merchantId != null &&
        merchantId.isNotEmpty;
    hasOfflineSession.value = ready;
    return ready;
  }

  Future<void> resumeOffline() async {
    if (busy.value) return;
    busy.value = true;
    try {
      final ready = await checkOfflineSession();
      if (!ready) {
        Get.snackbar(
          'Connexion hors ligne indisponible',
          'Connectez-vous une première fois avec Internet sur cet appareil.',
        );
        return;
      }
      final merchantId = (await api.merchantId)!;
      api.selectMerchant(merchantId);
      Get.offAllNamed<void>(AppRoutes.home);
    } finally {
      busy.value = false;
    }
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
    busy.value = true;
    try {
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
      Get.offAllNamed<void>(AppRoutes.home);
    } on DioException catch (error) {
      final detail = error.response?.data is Map
          ? (error.response?.data as Map)['detail']?.toString()
          : null;
      errorMessage.value = detail ?? _networkMessage(error);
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

  Future<void> logout() async {
    try {
      await api.dio.post<void>('/auth/logout');
    } catch (_) {
      // Révocation serveur best effort; le jeton local doit toujours être effacé.
    }
    await api.clearSession();
    api.selectMerchant('');
    Get.offAllNamed<void>(AppRoutes.auth);
  }
}
