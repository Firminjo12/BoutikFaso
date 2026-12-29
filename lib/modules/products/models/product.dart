import 'dart:typed_data';

enum ProductStockStatus { available, low, outOfStock }

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.purchasePrice,
    required this.salePrice,
    required this.quantity,
    required this.alertThreshold,
    this.trackStock = true,
    this.sku = '',
    this.description = '',
    this.imagePath,
    this.imageBytes,
    this.imageFilename,
  });

  final String id;
  final String name;
  final String category;
  final int purchasePrice;
  final int salePrice;
  final int quantity;
  final int alertThreshold;

  /// Faux pour un plat ou un service : vendu sans quantité ni alerte.
  final bool trackStock;
  final String sku;
  final String description;
  final String? imagePath;
  final Uint8List? imageBytes;
  final String? imageFilename;

  /// Unités comptées dans le stock.
  int get stockUnits => trackStock ? quantity : 0;

  /// Vrai si [units] unités peuvent être vendues.
  bool canSell(int units) => !trackStock || units <= quantity;

  ProductStockStatus get stockStatus {
    if (!trackStock) return ProductStockStatus.available;
    if (quantity == 0) return ProductStockStatus.outOfStock;
    if (quantity <= alertThreshold) return ProductStockStatus.low;
    return ProductStockStatus.available;
  }

  Product copyWith({
    String? id,
    String? name,
    String? category,
    int? purchasePrice,
    int? salePrice,
    int? quantity,
    int? alertThreshold,
    bool? trackStock,
    String? sku,
    String? description,
    String? imagePath,
    bool clearImage = false,
    Uint8List? imageBytes,
    String? imageFilename,
  }) => Product(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    purchasePrice: purchasePrice ?? this.purchasePrice,
    salePrice: salePrice ?? this.salePrice,
    quantity: quantity ?? this.quantity,
    alertThreshold: alertThreshold ?? this.alertThreshold,
    trackStock: trackStock ?? this.trackStock,
    sku: sku ?? this.sku,
    description: description ?? this.description,
    imagePath: clearImage ? null : imagePath ?? this.imagePath,
    imageBytes: clearImage ? null : imageBytes ?? this.imageBytes,
    imageFilename: clearImage ? null : imageFilename ?? this.imageFilename,
  );
}
