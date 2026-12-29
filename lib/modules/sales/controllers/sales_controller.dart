import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show DateUtils;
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

  /// Numéro affiché pour la prochaine vente, par exemple `BF-0249`.
  String get nextReceiptNumber {
    final pattern = RegExp(r'^BF-(\d+)$');
    final last = sales.fold(0, (highest, sale) {
      final match = pattern.firstMatch(sale.receiptNumber);
      return max(highest, int.tryParse(match?.group(1) ?? '') ?? 0);
    });
    return 'BF-${'${last + 1}'.padLeft(4, '0')}';
  }

  /// Répercute une vente locale sur le stock, les ventes et le client.
  void applyLocalSale(String operationId, Sale sale) {
    for (final line in sale.lines) {
      final product = productsController.productById(line.productId);
      if (product != null && !product.trackStock) continue;
      productsController.adjustProductStock(line.productId, -line.quantity);
      stockController.movements.insert(
        0,
        StockMovement(
          id: '$operationId-${line.productId}',
          productId: line.productId,
          productName: line.productName,
          type: StockMovementType.exit,
          quantity: line.quantity,
          date: sale.date,
          note: 'Produit vendu',
        ),
      );
    }
    sales.insert(0, sale);
    final clientId = sale.clientId;
    if (clientId == null) return;
    if (sale.paymentMethod == PaymentMethod.credit) {
      clientsController.registerCreditSale(clientId, sale);
    } else {
      clientsController.registerPaidSale(clientId, sale);
    }
  }

  /// Le propriétaire annule une vente du jour. Simple confort d’affichage :
  /// c’est le serveur qui décide. Suivi par `Obx`.
  bool canVoid(Sale sale) =>
      !ApiClient.localOnlyMode &&
      Get.find<RemoteDataController>().activeRole.value == 'owner' &&
      sale.id != null &&
      !sale.pending &&
      !sale.voided &&
      DateUtils.isSameDay(sale.date, DateTime.now());

  /// Dernier état connu d’une vente affichée. Suivi par `Obx`.
  bool isVoided(Sale sale) =>
      sales.any((item) => item.id == sale.id && item.voided) || sale.voided;

  /// Annule la vente sur le serveur. Renvoie le message d’erreur éventuel.
  Future<String?> voidSale(Sale sale) async {
    try {
      await ApiClient.instance.dio.post<void>(
        '${ApiClient.instance.merchantPath}/sales/${sale.id}/void',
      );
    } on DioException catch (e) {
      // Peut-être annulée ailleurs, ou réponse perdue : on relit le serveur.
      await Get.find<RemoteDataController>().loadFromServer();
      return isVoided(sale) ? null : ApiClient.messageOf(e);
    }
    final index = sales.indexWhere((item) => item.id == sale.id);
    if (index >= 0) sales[index] = sales[index].copyWith(voided: true);
    await Get.find<RemoteDataController>().loadFromServer();
    return null;
  }

  Future<Sale?> completeSale(CheckoutPayment payment) async {
    final cartLines = cartController.lines;
    if (cartLines.isEmpty || cartController.discountTooHigh) return null;
    final discount = cartController.discount.value;
    final total = cartController.total;
    final client = payment.clientId == null
        ? null
        : clientsController.clientById(payment.clientId);
    if (payment.clientId != null && client == null) return null;
    if (payment.method == PaymentMethod.credit && client == null) return null;

    for (final line in cartLines) {
      final product = productsController.products.firstWhereOrNull(
        (item) => item.id == line.product.id,
      );
      if (product == null || !product.canSell(line.quantity)) return null;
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
    // Un produit ou un client de la vente est peut-être encore en file.
    if (!ApiClient.localOnlyMode &&
        !sync.offline.value &&
        sync.pendingCount.value > 0) {
      await sync.syncNow();
    }
    // Le serveur attend une date seule, et seulement pour un crédit.
    final dueDate = payment.method == PaymentMethod.credit
        ? payment.dueDate?.toIso8601String().split('T').first
        : null;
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
          'discount_amount': discount,
          'due_date': ?dueDate,
          'note': payment.note,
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
        final localSale = Sale(
          receiptNumber: nextReceiptNumber,
          date: DateTime.now(),
          paymentMethod: payment.method,
          lines: [
            for (var index = 0; index < cartLines.length; index++)
              SaleLine(
                productId: productIds[index]!,
                productName: cartLines[index].product.name,
                quantity: cartLines[index].quantity,
                unitPrice: cartLines[index].product.salePrice,
                purchasePrice: cartLines[index].product.purchasePrice,
              ),
          ],
          total: total,
          discount: discount,
          pending: true,
          clientId: client?.id,
          clientName: client?.name,
          amountReceived: payment.amountReceived,
          dueDate: payment.dueDate,
          note: payment.note,
        );
        await sync.enqueue(
          'sale.create',
          {
            'client_id': ?clientId,
            'payment_method': method,
            'discount_amount': discount,
            'due_date': ?dueDate,
            'note': payment.note,
            'lines': [
              for (final line in localSale.lines)
                {'product_id': line.productId, 'quantity': line.quantity},
            ],
            // Relus au redémarrage ; le serveur ignore ces champs.
            'local_receipt_number': localSale.receiptNumber,
            'local_amount_received': ?payment.amountReceived,
            'local_due_date': ?payment.dueDate?.toIso8601String(),
            'local_note': payment.note,
            'local_total': total,
          },
          operationId: operationId,
          occurredAt: localSale.date,
        );
        applyLocalSale(operationId, localSale);
        cartController.clear();
        return localSale;
      }
      Get.snackbar('Vente refusée', ApiClient.messageOf(e));
      await Get.find<RemoteDataController>().loadFromServer();
      return null;
    }
  }
}
