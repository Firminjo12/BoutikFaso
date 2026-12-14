import 'package:flutter_test/flutter_test.dart';
import 'package:boutik_faso/modules/products/controllers/products_controller.dart';
import 'package:boutik_faso/modules/products/models/product.dart';

void main() {
  test('ProductsController adds and filters products correctly', () {
    final controller = ProductsController();
    expect(controller.products.length, equals(0));

    const product = Product(
      id: 'p1',
      name: 'Riz 5kg',
      category: 'Vivres',
      purchasePrice: 2000,
      salePrice: 2500,
      quantity: 10,
      alertThreshold: 2,
    );

    controller.products.add(product);
    expect(controller.products.length, equals(1));
    expect(controller.filteredProducts.length, equals(1));
    expect(controller.filteredProducts.first.name, equals('Riz 5kg'));

    controller.searchQuery.value = 'Sucre';
    expect(controller.filteredProducts.length, equals(0));

    controller.searchQuery.value = 'Riz';
    expect(controller.filteredProducts.length, equals(1));
  });
}
