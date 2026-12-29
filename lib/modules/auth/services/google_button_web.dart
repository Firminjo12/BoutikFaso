import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// Bouton officiel : dans un navigateur, Google n’en accepte pas d’autre.
/// [icon] : logo seul dans un rond, à côté du bouton Facebook.
Widget googleWebButton(double width, {bool icon = false}) => web.renderButton(
  configuration: icon
      ? web.GSIButtonConfiguration(
          type: web.GSIButtonType.icon,
          shape: web.GSIButtonShape.pill,
          size: web.GSIButtonSize.large,
          locale: 'fr',
        )
      : web.GSIButtonConfiguration(
          size: web.GSIButtonSize.large,
          text: web.GSIButtonText.continueWith,
          logoAlignment: web.GSIButtonLogoAlignment.center,
          minimumWidth: width.clamp(200, 400),
          locale: 'fr',
        ),
);
