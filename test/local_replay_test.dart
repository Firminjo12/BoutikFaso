import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import 'package:boutik_faso/core/api/api_client.dart';
import 'package:boutik_faso/core/api/offline_sync_service.dart';
import 'package:boutik_faso/core/api/remote_data_controller.dart';
import 'package:boutik_faso/modules/clients/controllers/clients_controller.dart';
import 'package:boutik_faso/modules/expenses/controllers/expenses_controller.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';
import 'package:boutik_faso/modules/shared/bindings/app_data_binding.dart';
import 'package:boutik_faso/modules/stock/controllers/stock_controller.dart';
import 'package:boutik_faso/modules/stock/models/stock_movement.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

/// Recrée les contrôleurs, comme après une fermeture de l’application.
void startApp() {
  Get.reset();
  AppDataBinding().dependencies();
}

/// Recharge les données, comme à chaque retour sur l’accueil.
Future<void> reload() async {
  await Get.find<RemoteDataController>().loadFromServer();
  await settle();
}

Product product({int quantity = 10}) => Product(
  id: 'local-1',
  name: 'Riz 5 kg',
  category: 'Vivres',
  purchasePrice: 2800,
  salePrice: 3500,
  quantity: quantity,
  alertThreshold: 5,
);

class _FakeServer implements HttpClientAdapter {
  final requests = <String>[];
  final pushedTypes = <String>[];
  DioExceptionType? failure;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final failure = this.failure;
    if (failure != null) {
      throw DioException(requestOptions: options, type: failure);
    }
    requests.add('${options.method} ${options.path}');
    if (options.method == 'DELETE') {
      if (options.path.endsWith('/refused')) {
        return _json({'detail': 'Crédit restant.'}, 409);
      }
      return ResponseBody.fromString('', 204);
    }
    if (options.path == '/sync/push') {
      final operations = (options.data as Map)['operations'] as List;
      pushedTypes.addAll(
        operations.map((item) => item['operation_type'].toString()),
      );
      return _json({
        'applied_count': operations.length,
        'results': [
          for (final item in operations)
            {'operation_id': item['operation_id'], 'status': 'applied'},
        ],
      }, 200);
    }
    return _json({}, 200);
  }

  ResponseBody _json(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    Get.testMode = true;
    await ApiClient.instance.startLocalSession(merchantName: 'Test');
    if (!ApiClient.localOnlyMode) {
      // Copie locale à relire quand le faux serveur ne fournit pas de données :
      // sans elle, l’application affiche une notification, impossible ici.
      await ApiClient.instance.storage.write(
        key: 'boutik_faso.cache.local-demo-account.local-demo-merchant',
        value: '{}',
      );
    }
    startApp();
  });
  tearDown(Get.reset);

  group('mode local', () {
    test('un mouvement de stock n’est compté qu’une fois', () async {
      Get.find<ProductsController>().saveProduct(product());
      await settle();
      final id = Get.find<ProductsController>().products.single.id;
      Get.find<StockController>().recordMovement(
        productId: id,
        type: StockMovementType.entry,
        quantity: 5,
        note: '',
      );
      await settle();

      await reload();
      await reload();
      expect(Get.find<ProductsController>().products.single.quantity, 15);
      expect(Get.find<StockController>().movements, hasLength(1));

      startApp();
      await reload();
      await reload();
      expect(Get.find<ProductsController>().products.single.quantity, 15);
      expect(Get.find<StockController>().movements, hasLength(1));
    });

    test('un ajustement depuis la fiche n’est compté qu’une fois', () async {
      Get.find<ProductsController>().saveProduct(product());
      await settle();
      final controller = Get.find<ProductsController>();
      controller.saveProduct(controller.products.single.copyWith(quantity: 14));
      await settle();

      await reload();
      expect(controller.products.single.quantity, 14);

      startApp();
      await reload();
      expect(Get.find<ProductsController>().products.single.quantity, 14);
    });

    test(
      'les suppressions survivent au rechargement et au redémarrage',
      () async {
        final products = Get.find<ProductsController>();
        final clients = Get.find<ClientsController>();
        final expenses = Get.find<ExpensesController>();
        products.saveProduct(product(quantity: 0));
        clients.addClient(name: 'Awa', phone: '70000000');
        expenses.addExpense(
          description: 'Taxi',
          category: 'Transport',
          amount: 500,
          date: DateTime.now(),
        );
        await settle();
        for (final name in ['Hygiène', 'Boissons', 'Jouets']) {
          expect(products.addCategory(name), isTrue);
        }
        await settle();

        expect(products.deleteProduct(products.products.single.id), isTrue);
        expect(clients.deleteClient(clients.clients.single.id), isTrue);
        expenses.deleteExpense(expenses.expenses.single.id);
        expect(products.deleteCategory('Jouets'), isTrue);
        expect(products.deleteCategory('Boissons'), isTrue);
        await settle();

        for (final restart in [false, true]) {
          if (restart) startApp();
          await reload();
          expect(Get.find<ProductsController>().products, isEmpty);
          expect(Get.find<ClientsController>().clients, isEmpty);
          expect(Get.find<ExpensesController>().expenses, isEmpty);
          expect(Get.find<ProductsController>().categories, [
            'Vivres',
            'Hygiène',
          ]);
        }
      },
    );

    test(
      'catégorie renommée, description et photo survivent au redémarrage',
      () async {
        final products = Get.find<ProductsController>();
        products.saveProduct(
          product().copyWith(
            description: 'Sac de 5 kg',
            imageBytes: Uint8List.fromList([1, 2, 3]),
            imageFilename: 'riz.png',
          ),
        );
        await settle();
        products.addCategory('Hygiène');
        products.addCategory('Boissons');
        await settle();
        expect(products.renameCategory('Vivres', 'Alimentation'), isTrue);
        expect(products.renameCategory('Hygiène', 'Soins'), isTrue);
        await settle();

        for (final restart in [false, true]) {
          if (restart) startApp();
          await reload();
          final controller = Get.find<ProductsController>();
          final rice = controller.products.single;
          expect(controller.categories, ['Alimentation', 'Soins', 'Boissons']);
          expect(rice.category, 'Alimentation');
          expect(rice.description, 'Sac de 5 kg');
          expect(rice.imageBytes, [1, 2, 3]);
          expect(rice.imageFilename, 'riz.png');
        }

        // La photo retirée ne revient pas.
        final controller = Get.find<ProductsController>();
        controller.saveProduct(
          controller.products.single.copyWith(clearImage: true),
        );
        await settle();
        startApp();
        await reload();
        expect(
          Get.find<ProductsController>().products.single.imageBytes,
          isNull,
        );
      },
    );

    test('supprimer une dépense en cours de création la supprime', () async {
      final expenses = Get.find<ExpensesController>();
      expenses.addExpense(
        description: 'Taxi',
        category: 'Transport',
        amount: 500,
        date: DateTime.now(),
      );
      expenses.deleteExpense(expenses.expenses.single.id);
      await settle();

      startApp();
      await reload();
      expect(Get.find<ExpensesController>().expenses, isEmpty);
    });
  }, skip: !ApiClient.localOnlyMode);

  // flutter test --dart-define=LOCAL_ONLY_MODE=false test/local_replay_test.dart
  test('les suppressions passent par DELETE, jamais par /sync/push', () async {
    final server = _FakeServer();
    final sync = Get.find<OfflineSyncService>();
    final queueKey =
        'boutik_faso.sync.queue.local-demo-account.local-demo-merchant';
    Map<String, dynamic> operation(String id, String type, Map payload) => {
      'operation_id': id,
      'idempotency_key': 'bf-$id',
      'operation_type': type,
      'payload': payload,
      'occurred_at': DateTime.now().toIso8601String(),
      'status': 'pending',
    };
    await ApiClient.instance.storage.write(
      key: queueKey,
      value: jsonEncode([
        operation('p1', 'product.create', {'name': 'Riz'}),
        operation('d1', 'product.delete', {'product_id': 'p1'}),
        operation('d2', 'client.delete', {'client_id': 'refused'}),
        operation('d3', 'category.delete', {'category_id': null, 'name': 'X'}),
        operation('e1', 'expense.create', {'label': 'Taxi'}),
      ]),
    );
    ApiClient.instance.dio.httpClientAdapter = server;

    await sync.syncNow();

    expect(server.pushedTypes, ['product.create', 'expense.create']);
    expect(server.requests.take(4), [
      'POST /sync/push',
      'DELETE /merchants/local-demo-merchant/products/p1',
      'DELETE /merchants/local-demo-merchant/clients/refused',
      'POST /sync/push',
    ]);
    expect(sync.pendingOperations.single['operation_id'], 'd2');
    expect(sync.pendingOperations.single['message'], 'Crédit restant.');
  }, skip: ApiClient.localOnlyMode);

  test(
    'une coupure passe hors ligne, une panne serveur signale une erreur',
    () async {
      final server = _FakeServer()..failure = DioExceptionType.connectionError;
      ApiClient.instance.dio.httpClientAdapter = server;
      final sync = Get.find<OfflineSyncService>();
      await sync.enqueue('client.create', {'full_name': 'Awa'});
      await settle();
      expect(sync.offline.value, isTrue);
      expect(sync.lastError.value, isEmpty);
      expect(sync.pendingCount.value, 1);

      server.failure = DioExceptionType.receiveTimeout;
      await sync.synchronize();
      expect(sync.offline.value, isFalse);
      expect(
        sync.lastError.value,
        'Le serveur ne répond pas. Rien n’est perdu.',
      );

      server.failure = null;
      await sync.synchronize();
      expect(sync.lastError.value, isEmpty);
      expect(sync.pendingCount.value, 0);
      expect(sync.confirmedOperations, hasLength(1));
      expect(sync.lastSyncAt.value, isNotNull);
    },
    skip: ApiClient.localOnlyMode,
  );
}
