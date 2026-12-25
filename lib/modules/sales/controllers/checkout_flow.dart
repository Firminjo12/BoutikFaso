import 'package:get/get.dart';

import '../models/sale.dart';
import 'sales_controller.dart';

/// Enregistre la vente du panier et prévient si elle est refusée.
Future<Sale?> recordSale(CheckoutPayment payment) async {
  final sale = await Get.find<SalesController>().completeSale(payment);
  if (sale == null && !Get.isSnackbarOpen) {
    Get.snackbar(
      'Vente non enregistrée',
      'Vérifiez les quantités et la remise du panier avant de réessayer.',
    );
  }
  return sale;
}
