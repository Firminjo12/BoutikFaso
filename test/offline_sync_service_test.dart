import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('les ajouts simultanés à la file ne sont pas perdus', () async {
    FlutterSecureStorage.setMockInitialValues({
      'boutik_faso.active_merchant': 'merchant-test',
      'boutik_faso.account_id': 'account-test',
    });
    final sync = OfflineSyncService();

    await Future.wait([
      for (var index = 0; index < 20; index++)
        sync.enqueue('expense.create', {'label': 'Dépense $index'}),
    ]);

    final raw = await ApiClient.instance.storage.read(
      key: 'boutik_faso.sync.queue.account-test.merchant-test',
    );
    final queue = jsonDecode(raw!) as List<dynamic>;

    expect(queue, hasLength(20));
    expect(sync.pendingCount.value, 20);
    expect(sync.pendingOperations, hasLength(20));
  });
}
