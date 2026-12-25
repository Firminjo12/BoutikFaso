import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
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

  int get totalUnits => productsController.products.fold(
    0,
    (total, product) => total + product.quantity,
  );

  int get entryUnits => movements
      .where((movement) => movement.type == StockMovementType.entry)
      .fold(0, (total, movement) => total + movement.quantity);

  int get todayEntryUnits => _todayUnits(StockMovementType.entry);

  int get todayExitUnits => _todayUnits(StockMovementType.exit);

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

  int get exitUnits => movements
      .where((movement) => movement.type == StockMovementType.exit)
      .fold(0, (total, movement) => total + movement.quantity);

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
      StockMovementFilter.exits => movement.type == StockMovementType.exit,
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
      StockMovementType.entry => quantity,
      StockMovementType.exit || StockMovementType.loss => -quantity,
    };
    if (!productsController.adjustProductStock(productId, delta)) return false;

    movements.insert(
      0,
      StockMovement(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        productId: productId,
        productName: product.name,
        type: type,
        quantity: quantity,
        date: DateTime.now(),
        note: note.trim(),
      ),
    );
    unawaited(_persistMovement(productId, type, quantity, note));
    return true;
  }

  Future<void> _persistMovement(
    String productId,
    StockMovementType type,
    int quantity,
    String note,
  ) async {
    try {
      await ApiClient.instance.dio.post<void>(
        '${ApiClient.instance.merchantPath}/stock/movements',
        data: {
          'product_id': productId,
          'movement_type': switch (type) {
            StockMovementType.entry => 'entry',
            StockMovementType.exit => 'exit',
            StockMovementType.loss => 'loss',
          },
          'quantity': quantity,
          'note': note.trim(),
        },
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('stock.movement', {
          'product_id': productId,
          'movement_type': switch (type) {
            StockMovementType.entry => 'entry',
            StockMovementType.exit => 'exit',
            StockMovementType.loss => 'loss',
          },
          'quantity': quantity,
          'note': note.trim().isEmpty ? null : note.trim(),
        });
        return;
      }
      final data = e.response?.data;
      Get.snackbar(
        'Mouvement non enregistré',
        data is Map ? '${data['detail']}' : e.message ?? 'Erreur serveur.',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }
}
