import 'dart:async';

import 'package:boutik_faso/core/api/api_client.dart';

/// Les tests tournent sans serveur, sauf avec `LOCAL_ONLY_MODE=false`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ApiClient.localOnlyMode = const bool.fromEnvironment(
    'LOCAL_ONLY_MODE',
    defaultValue: true,
  );
  await testMain();
}
