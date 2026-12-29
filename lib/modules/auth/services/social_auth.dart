import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

enum SocialProvider {
  google('Google'),
  facebook('Facebook');

  const SocialProvider(this.label);

  final String label;
}

/// Jeton du fournisseur, sous le nom attendu par le serveur.
typedef SocialToken = Map<String, String>;

/// Échec à montrer à l’utilisateur.
class SocialFailure implements Exception {
  const SocialFailure(this.message);

  final String message;
}

/// Obtient un jeton Google ou Facebook. Seul le serveur le vérifie et ouvre la
/// session : rien ici ne prouve l’identité.
class SocialAuth {
  SocialAuth._();

  static SocialAuth instance = SocialAuth._();

  // Identifiants publics, visibles dans toute application publiée ; .env peut
  // les remplacer. La clé secrète de Facebook reste sur le serveur.
  static const _googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '220292647637-eu9uqr5fi8v4l7035kjanihtriuc85ii.apps.googleusercontent.com',
  );
  static const _facebookAppId = String.fromEnvironment(
    'FACEBOOK_APP_ID',
    defaultValue: '1494585986095608',
  );
  static const _facebookClientToken = String.fromEnvironment(
    'FACEBOOK_CLIENT_TOKEN',
  );
  static const _timeout = Duration(seconds: 15);

  Future<void>? _googleReady;
  Future<void>? _facebookReady;

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool isAvailable(SocialProvider provider) =>
      (kIsWeb || _android) &&
      switch (provider) {
        SocialProvider.google => _googleClientId.isNotEmpty,
        // Le kit Android refuse de démarrer sans jeton client.
        SocialProvider.facebook =>
          _facebookAppId.isNotEmpty &&
              (kIsWeb || _facebookClientToken.isNotEmpty),
      };

  /// Dans un navigateur, Google impose son bouton ; le jeton arrive alors par
  /// [googleTokens].
  bool get usesGoogleButton => kIsWeb && isAvailable(SocialProvider.google);

  Stream<SocialToken> get googleTokens => GoogleSignIn
      .instance
      .authenticationEvents
      .where((event) => event is GoogleSignInAuthenticationEventSignIn)
      .map(
        (event) =>
            _googleToken((event as GoogleSignInAuthenticationEventSignIn).user),
      );

  /// Prépare les kits avant l’appui : un navigateur bloque une fenêtre ouverte
  /// trop longtemps après le clic.
  void prepare() {
    if (!kIsWeb) return;
    if (isAvailable(SocialProvider.google)) unawaited(_prepareGoogle());
    if (isAvailable(SocialProvider.facebook)) unawaited(_prepareFacebook());
  }

  Future<void> _prepareGoogle() =>
      _googleReady ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? _googleClientId : null,
        // Le jeton est émis pour l’identifiant que le serveur vérifie.
        serverClientId: kIsWeb ? null : _googleClientId,
      );

  Future<void> _prepareFacebook() => _facebookReady ??= kIsWeb
      ? FacebookAuth.instance.webAndDesktopInitialize(
          appId: _facebookAppId,
          cookie: false,
          xfbml: false,
          version: 'v24.0',
        )
      : Future<void>.value();

  /// Ouvre la fenêtre du fournisseur. `null` : l’utilisateur a annulé.
  Future<SocialToken?> signIn(SocialProvider provider) async {
    try {
      return await switch (provider) {
        SocialProvider.google => _google(),
        SocialProvider.facebook => _facebook(),
      };
    } on TimeoutException {
      throw SocialFailure(
        '${provider.label} ne répond pas. Vérifiez votre connexion Internet.',
      );
    } on PlatformException {
      throw SocialFailure('La connexion avec ${provider.label} a échoué.');
    }
  }

  Future<SocialToken?> _google() async {
    await _prepareGoogle().timeout(_timeout);
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = _googleToken(account);
      // Téléphone partagé : la prochaine fois, le compte est redemandé.
      await GoogleSignIn.instance.signOut();
      return token;
    } on GoogleSignInException catch (error) {
      if (kDebugMode) debugPrint('Google : $error');
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw switch (error.code) {
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          const SocialFailure(
            'Google refuse cette application : elle n’est pas encore '
            'enregistrée dans la console Firebase.',
          ),
        _ => const SocialFailure('La connexion avec Google a échoué.'),
      };
    }
  }

  static SocialToken _googleToken(GoogleSignInAccount account) => {
    'id_token': account.authentication.idToken ?? '',
  };

  Future<SocialToken?> _facebook() async {
    await _prepareFacebook().timeout(_timeout);
    final result = await FacebookAuth.instance.login(
      loginTracking: LoginTracking.enabled,
    );
    final token = result.accessToken?.tokenString;
    if (result.status == LoginStatus.success && token != null) {
      // Sur le web, cela déconnecterait aussi l’utilisateur de Facebook.
      if (!kIsWeb) await FacebookAuth.instance.logOut();
      return {'access_token': token};
    }
    if (result.status == LoginStatus.cancelled) return null;
    throw const SocialFailure('La connexion avec Facebook a échoué.');
  }
}
