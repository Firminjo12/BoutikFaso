import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../cashier/controllers/cart_controller.dart';
import '../../clients/controllers/clients_controller.dart';
import '../../products/controllers/products_controller.dart';
import '../../stock/controllers/stock_controller.dart';
import '../../stock/models/stock_movement.dart';
import '../models/sale.dart';

class SalesController extends GetxController {
  SalesController({
    required this.cartController,
    required this.productsController,
    required this.stockController,
    required this.clientsController,
  });

  final CartController cartController;
  final ProductsController productsController;
  final StockController stockController;
  final ClientsController clientsController;
  final sales = <Sale>[].obs;

  Future<Sale?> completeSale(CheckoutPayment payment) async {
    final cartLines = cartController.lines;
    if (cartLines.isEmpty) return null;
    final client = payment.clientId == null
        ? null
        : clientsController.clientById(payment.clientId);
    if (payment.clientId != null && client == null) return null;
    if (payment.method == PaymentMethod.credit && client == null) return null;

    for (final line in cartLines) {
      final product = productsController.products.firstWhereOrNull(
        (item) => item.id == line.product.id,
      );
      if (product == null || line.quantity > product.quantity) return null;
    }

    String? clientId;
    List<String?>? productIds;
    final method = switch (payment.method) {
      PaymentMethod.cash => 'cash',
      PaymentMethod.orangeMoney => 'orange_money',
      PaymentMethod.moovMoney => 'moov_money',
      PaymentMethod.credit => 'credit',
    };
    final sync = Get.find<OfflineSyncService>();
    final operationId = sync.createOperationId();
    try {
      clientId = client == null
          ? null
          : await clientsController.ensureRemoteClient(client.id);
      if (client != null && clientId == null) return null;
      productIds = await Future.wait(
        cartLines.map(
          (line) => productsController.ensureRemoteProduct(line.product.id),
        ),
      );
      if (productIds.any((id) => id == null)) return null;
      final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
        '${ApiClient.instance.merchantPath}/sales',
        data: {
          ...?(clientId == null ? null : {'client_id': clientId}),
          'payment_method': method,
          'lines': [
            for (var index = 0; index < cartLines.length; index++)
              {
                'product_id': productIds[index],
                'quantity': cartLines[index].quantity,
              },
          ],
        },
        options: Options(
          headers: {'Idempotency-Key': sync.idempotencyKeyFor(operationId)},
        ),
      );
      cartController.clear();
      final sale = Get.find<RemoteDataController>()
          .saleFromApi(response.data!)
          .copyWith(amountReceived: payment.amountReceived);
      await Get.find<RemoteDataController>().loadFromServer();
      return sale;
    } on DioException catch (e) {
      if (e.response == null) {
        if (productIds == null || productIds.any((id) => id == null)) {
          Get.snackbar(
            'Vente en attente',
            'Un produit doit être créé ou synchronisé avant cette vente.',
          );
          return null;
        }
        final occurredAt = DateTime.now();
        final localClientId = clientId ?? client?.id;
        await sync.enqueue(
          'sale.create',
          {
            'client_id': ?clientId,
            'payment_method': method,
            'lines': [
              for (var index = 0; index < cartLines.length; index++)
                {
                  'product_id': productIds[index],
                  'quantity': cartLines[index].quantity,
                },
            ],
          },
          operationId: operationId,
          occurredAt: occurredAt,
        );
        final localSale = Sale(
          receiptNumber:
              'BF-LOCAL-${operationId.substring(0, 8).toUpperCase()}',
          date: occurredAt,
          paymentMethod: payment.method,
          lines: [
            for (var index = 0; index < cartLines.length; index++)
              SaleLine(
                productId: productIds[index] ?? cartLines[index].product.id,
                productName: cartLines[index].product.name,
                quantity: cartLines[index].quantity,
                unitPrice: cartLines[index].product.salePrice,
                purchasePrice: cartLines[index].product.purchasePrice,
              ),
          ],
          total: cartLines.fold(0, (sum, line) => sum + line.total),
          clientId: localClientId,
          clientName: client?.name,
          amountReceived: payment.amountReceived,
        );
        for (var index = 0; index < cartLines.length; index++) {
          final line = cartLines[index];
          final productId = productIds[index]!;
          productsController.adjustProductStock(productId, -line.quantity);
          stockController.movements.insert(
            0,
            StockMovement(
              id: '$operationId-$productId',
              productId: productId,
              productName: line.product.name,
              type: StockMovementType.exit,
              quantity: line.quantity,
              date: occurredAt,
              note: 'Vente hors ligne · ${localSale.receiptNumber}',
            ),
          );
        }
        sales.insert(0, localSale);
        if (localClientId != null) {
          if (payment.method == PaymentMethod.credit) {
            clientsController.registerCreditSale(localClientId, localSale);
          } else {
            clientsController.registerPaidSale(localClientId, localSale);
          }
        }
        cartController.clear();
        Get.snackbar(
          'Vente enregistrée hors ligne',
          'Elle sera synchronisée au retour du réseau.',
        );
        return localSale;
      }
      final data = e.response?.data;
      Get.snackbar(
        'Vente refusée',
        data is Map ? '${data['detail']}' : e.message ?? 'Erreur serveur.',
      );
      await Get.find<RemoteDataController>().loadFromServer();
      return null;
    }
  }
}
