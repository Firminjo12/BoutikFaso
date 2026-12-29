import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/routes/app_routes.dart';
import 'package:boutik_faso/modules/auth/controllers/auth_controller.dart';
import 'package:boutik_faso/modules/auth/services/social_auth.dart';

/// Répond à la place du serveur.
class _Server extends Interceptor {
  final sent = <Map<String, dynamic>>[];
  late (int, Map<String, dynamic>) Function(Map<String, dynamic> body) social;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    var (status, data) = (200, <String, dynamic>{});
    if (options.path == '/auth/social/google') {
      final body = (options.data as Map).cast<String, dynamic>();
      sent.add(body);
      (status, data) = social(body);
    } else if (options.path == '/me') {
      data = {
        'user': {'id': 'compte-1'},
      };
    }
    final response = Response<Map<String, dynamic>>(
      requestOptions: options,
      statusCode: status,
      data: data,
    );
    if (status < 400) return handler.resolve(response);
    handler.reject(
      DioException.badResponse(
        statusCode: status,
        requestOptions: options,
        response: response,
      ),
    );
  }
}

void main() {
  const session = {
    'access_token': 'acces',
    'refresh_token': 'renouvellement',
    'active_merchant_id': null,
  };
  const token = {'id_token': 'jeton'};
  late _Server server;
  late AuthController auth;

  Future<void> open(WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    Get.reset();
    Get.put(OfflineSyncService(), permanent: true);
    server = _Server();
    // En premier : le mode démonstration refuserait l’appel.
    ApiClient.instance.dio.interceptors.insert(0, server);
    addTearDown(() => ApiClient.instance.dio.interceptors.remove(server));
    auth = Get.put(AuthController(), permanent: true);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.auth,
        getPages: [
          GetPage<void>(
            name: AppRoutes.auth,
            page: () => const Scaffold(body: Text('connexion')),
          ),
          GetPage<void>(
            name: AppRoutes.home,
            page: () => const Scaffold(body: Text('accueil')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    Get.find<OfflineSyncService>().onClose();
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('le jeton Google ouvre la session', (tester) async {
    await open(tester);
    server.social = (_) => (200, session);
    auth.socialSignIn(SocialProvider.google, token);
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
    expect(await ApiClient.instance.accessToken, 'acces');
    expect(server.sent.single, token);
    await close(tester);
  });

  testWidgets('le téléphone est demandé, puis redemandé s’il est pris', (
    tester,
  ) async {
    await open(tester);
    server.social = (body) => switch (body['phone']) {
      null => (400, {'code': 'phone_required', 'detail': 'Téléphone ?'}),
      '70000001' => (409, {'code': 'account_exists', 'detail': 'Déjà pris.'}),
      _ => (201, session),
    };
    auth.socialSignIn(SocialProvider.google, token);
    await tester.pumpAndSettle();
    for (final phone in ['70000001', '70000002']) {
      await tester.enterText(find.byType(TextFormField), phone);
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      if (phone == '70000001') expect(find.text('Déjà pris.'), findsOneWidget);
    }
    expect(find.text('accueil'), findsOneWidget);
    expect(server.sent, hasLength(3));
    await close(tester);
  });

  testWidgets('annuler ou être refusé laisse sur la connexion', (tester) async {
    await open(tester);
    server.social = (_) => (400, {'code': 'phone_required', 'detail': '?'});
    auth.socialSignIn(SocialProvider.google, token);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(auth.busy.value, isFalse);
    expect(auth.errorMessage.value, '');

    server.social = (_) =>
        (409, {'code': 'account_exists', 'detail': 'Un compte existe déjà.'});
    auth.socialSignIn(SocialProvider.google, token);
    await tester.pumpAndSettle();
    expect(auth.errorMessage.value, 'Un compte existe déjà.');
    expect(find.text('connexion'), findsOneWidget);
    expect(await ApiClient.instance.accessToken, isNull);
    await close(tester);
  });
}
