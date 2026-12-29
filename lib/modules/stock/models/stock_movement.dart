import '../../../core/utils/formatters.dart';

enum StockMovementType {
  entry('Entrée'),
  exit('Sortie'),
  loss('Perte'),

  /// Retour en stock d’une vente annulée, créé par le serveur.
  reversal('Annulation');

  bool get adds => this == entry || this == reversal;

  const StockMovementType(this.label);

  final String label;
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.date,
    required this.note,
  });

  final String id;
  final String productId;
  final String productName;
  final StockMovementType type;
  final int quantity;
  final DateTime date;
  final String note;

  /// Par exemple `+20 unités`.
  String get signedQuantity =>
      '${type.adds ? '+' : '−'}${formatCount(quantity, 'unité')}';

  /// Par exemple `21 nov. · Réapprovisionnement`.
  String get summary =>
      '${formatShortDate(date)} · ${note.isEmpty ? type.label : note}';
}
