import '../../../core/utils/formatters.dart';

enum PaymentMethod { cash, orangeMoney, moovMoney, credit }

extension PaymentMethodLabel on PaymentMethod {
  String get label => switch (this) {
    PaymentMethod.cash => 'Espèces',
    PaymentMethod.orangeMoney => 'Orange Money',
    PaymentMethod.moovMoney => 'Moov Money',
    PaymentMethod.credit => 'Crédit client',
  };
}

class SaleLine {
  const SaleLine({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.purchasePrice = 0,
  });

  final String productId;
  final String productName;
  final int quantity;
  final int unitPrice;
  final int purchasePrice;

  int get total => quantity * unitPrice;
  int get estimatedMargin => quantity * (unitPrice - purchasePrice);
}

class Sale {
  const Sale({
    required this.receiptNumber,
    required this.date,
    required this.paymentMethod,
    required this.lines,
    required this.total,
    this.clientId,
    this.clientName,
    this.amountReceived,
    this.dueDate,
    this.note = '',
    this.discount = 0,
    this.pending = false,
    this.id,
    this.voided = false,
  });

  /// Identifiant du serveur, absent d’une vente faite hors ligne.
  final String? id;

  /// Vente annulée : gardée dans l’historique, mais plus comptée.
  final bool voided;
  final String receiptNumber;
  final DateTime date;
  final PaymentMethod paymentMethod;
  final List<SaleLine> lines;

  /// Montant payé, remise déduite.
  final int total;
  final int discount;

  /// Vente encore absente du serveur.
  final bool pending;
  final String? clientId;
  final String? clientName;
  final int? amountReceived;
  final DateTime? dueDate;
  final String note;
  int? get changeDue => amountReceived == null ? null : amountReceived! - total;

  Sale copyWith({int? amountReceived, bool? pending, bool? voided}) => Sale(
    id: id,
    voided: voided ?? this.voided,
    receiptNumber: receiptNumber,
    date: date,
    paymentMethod: paymentMethod,
    lines: lines,
    total: total,
    clientId: clientId,
    clientName: clientName,
    amountReceived: amountReceived ?? this.amountReceived,
    dueDate: dueDate,
    note: note,
    discount: discount,
    pending: pending ?? this.pending,
  );

  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);

  /// Par exemple `Espèces · 5 unités · 2 produits`.
  String get summary => [
    paymentMethod.label,
    formatCount(itemCount, 'unité'),
    formatCount(lines.length, 'produit'),
  ].join(' · ');
}

class CheckoutPayment {
  const CheckoutPayment({
    required this.method,
    this.clientId,
    this.amountReceived,
    this.dueDate,
    this.note = '',
  });

  final PaymentMethod method;
  final String? clientId;
  final int? amountReceived;
  final DateTime? dueDate;
  final String note;
}
