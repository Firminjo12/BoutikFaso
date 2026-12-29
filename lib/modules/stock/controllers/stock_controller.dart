import 'dart:async';

import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../products/controllers/products_controller.dart';
import '../../products/models/product.dart';
import '../models/stock_movement.dart';

enum StockMovementFilter { all, entries, exits, losses }

class StockController extends GetxController {
  StockController({required this.productsController});

  final ProductsController productsController;
  final movements = <StockMovement>[].obs;
  final selectedFilter = StockMovementFilter.all.obs;

  /// Les plats et services, vendus sans quantité, n’ont pas de stock.
  List<Product> get trackedProducts =>
      productsController.products.where((item) => item.trackStock).toList();

  int get totalUnits =>
      trackedProducts.fold(0, (total, product) => total + product.quantity);

  int get entryUnits => movements
      .where((movement) => movement.type == StockMovementType.entry)
      .fold(0, (total, movement) => total + movement.quantity);

  int get todayEntryUnits => _todayUnits(StockMovementType.entry);

  /// Une vente annulée ne compte plus comme une sortie.
  int get todayExitUnits =>
      _todayUnits(StockMovementType.exit) -
      _todayUnits(StockMovementType.reversal);

  int get todayLossUnits => _todayUnits(StockMovementType.loss);

  int _todayUnits(StockMovementType type) {
    final now = DateTime.now();
    return movements
        .where(
          (movement) =>
              movement.type == type &&
              movement.date.year == now.year &&
              movement.date.month == now.month &&
              movement.date.day == now.day,
        )
        .fold(0, (total, movement) => total + movement.quantity);
  }

  int get exitUnits => movements.fold(
    0,
    (total, movement) => switch (movement.type) {
      StockMovementType.exit => total + movement.quantity,
      StockMovementType.reversal => total - movement.quantity,
      _ => total,
    },
  );

  int get lossUnits => movements
      .where((movement) => movement.type == StockMovementType.loss)
      .fold(0, (total, movement) => total + movement.quantity);

  int get lowStockProducts => productsController.products
      .where((product) => product.stockStatus == ProductStockStatus.low)
      .length;

  int get outOfStockProducts => productsController.products
      .where((product) => product.stockStatus == ProductStockStatus.outOfStock)
      .length;

  List<Product> get alertProducts =>
      productsController.products
          .where(
            (product) => product.stockStatus != ProductStockStatus.available,
          )
          .toList()
        ..sort((a, b) => a.quantity.compareTo(b.quantity));

  List<StockMovement> get filteredMovements => movements.where((movement) {
    return switch (selectedFilter.value) {
      StockMovementFilter.all => true,
      StockMovementFilter.entries => movement.type == StockMovementType.entry,
      StockMovementFilter.exits =>
        movement.type == StockMovementType.exit ||
            movement.type == StockMovementType.reversal,
      StockMovementFilter.losses => movement.type == StockMovementType.loss,
    };
  }).toList();

  bool recordMovement({
    required String productId,
    required StockMovementType type,
    required int quantity,
    required String note,
  }) {
    if (quantity < 1) return false;
    final index = productsController.products.indexWhere(
      (product) => product.id == productId,
    );
    if (index == -1) return false;
    final product = productsController.products[index];
    final delta = switch (type) {
      StockMovementType.entry || StockMovementType.reversal => quantity,
      StockMovementType.exit || StockMovementType.loss => -quantity,
    };
    if (!productsController.adjustProductStock(productId, delta)) return false;

    final operationId = Get.find<OfflineSyncService>().createOperationId();
    movements.insert(
      0,
      StockMovement(
        id: operationId,
        productId: productId,
        productName: product.name,
        type: type,
        quantity: quantity,
        date: DateTime.now(),
        note: note.trim(),
      ),
    );
    unawaited(_persistMovement(operationId, productId, type, quantity, note));
    return true;
  }

  Future<void> _persistMovement(
    String operationId,
    String productId,
    StockMovementType type,
    int quantity,
    String note,
  ) async {
    // Le produit peut être en cours de création.
    final id = await productsController.ensureRemoteProduct(productId);
    try {
      final sent = await Get.find<OfflineSyncService>().send('stock.movement', {
        'product_id': id ?? productId,
        'movement_type': type.name,
        'quantity': quantity,
        'note': note.trim().isEmpty ? null : note.trim(),
      }, operationId: operationId);
      if (sent.queued) return;
    } on SyncRefused catch (e) {
      Get.snackbar('Mouvement non enregistré', e.message);
    }
    await Get.find<RemoteDataController>().loadFromServer();
  }
}
