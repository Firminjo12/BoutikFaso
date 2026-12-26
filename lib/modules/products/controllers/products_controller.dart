import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart' hide FormData, MultipartFile;
import 'package:http_parser/http_parser.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/api/offline_sync_service.dart';
import '../../cashier/controllers/cart_controller.dart';
import '../models/product.dart';
import '../services/product_image_store.dart';

enum ProductStatusFilter { all, available, low, outOfStock }

class ProductsController extends GetxController {
  final categories = <String>['Vivres', 'Hygiène', 'Boissons'].obs;
  final searchQuery = ''.obs;
  final selectedCategory = 'Toutes les catégories'.obs;
  final selectedStatus = ProductStatusFilter.all.obs;

  final products = <Product>[].obs;
  final Map<String, Future<String?>> _pendingProductCreates = {};
  final Map<String, String> _serverProductIds = {};

  List<Product> get filteredProducts {
    final query = searchQuery.value.trim().toLowerCase();
    return products.where((product) {
      final matchesQuery =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query) ||
          product.sku.toLowerCase().contains(query);
      final matchesCategory =
          selectedCategory.value == 'Toutes les catégories' ||
          product.category == selectedCategory.value;
      final matchesStatus = switch (selectedStatus.value) {
        ProductStatusFilter.all => true,
        ProductStatusFilter.available =>
          product.stockStatus == ProductStockStatus.available,
        ProductStatusFilter.low =>
          product.stockStatus == ProductStockStatus.low,
        ProductStatusFilter.outOfStock =>
          product.stockStatus == ProductStockStatus.outOfStock,
      };
      return matchesQuery && matchesCategory && matchesStatus;
    }).toList();
  }

  void saveProduct(Product product) {
    final index = products.indexWhere((item) => item.id == product.id);
    final previous = index < 0 ? null : products[index];
    if (index == -1) {
      products.insert(0, product);
    } else {
      products[index] = product;
    }
    if (previous == null) {
      _pendingProductCreates[product.id] = _persistProduct(product, previous);
    } else {
      unawaited(_persistProduct(product, previous));
    }
  }

  /// Retrouve un produit même si son identifiant local a été remplacé.
  Product? productById(String id) {
    final currentId = _serverProductIds[id] ?? id;
    return products.firstWhereOrNull((item) => item.id == currentId);
  }

  Future<String?> ensureRemoteProduct(String id) async {
    if (_serverProductIds.containsKey(id)) return _serverProductIds[id];
    if (RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) return id;
    return _pendingProductCreates[id];
  }

  Future<String?> _persistProduct(Product product, Product? previous) async {
    final api = ApiClient.instance;
    final remote = Get.find<RemoteDataController>();
    try {
      String? categoryId = remote.categoryIds[product.category];

      if (categoryId == null &&
          product.category.isNotEmpty &&
          product.category != 'Sans catégorie') {
        try {
          final catResponse = await api.dio.post<Map<String, dynamic>>(
            '${api.merchantPath}/categories',
            data: {'name': product.category},
          );
          categoryId = catResponse.data!['id'].toString();
          remote.categoryIds[product.category] = categoryId;
          if (!categories.contains(product.category)) {
            categories.add(product.category);
          }
        } on DioException catch (e) {
          if (e.response?.statusCode == 409) {
            await remote.loadFromServer();
            categoryId = remote.categoryIds[product.category];
          }
        }
      }

      late final Map<String, dynamic> result;
      if (previous == null) {
        result = (await api.dio.post<Map<String, dynamic>>(
          '${api.merchantPath}/products',
          data: {
            'name': product.name,
            'category_id': categoryId,
            'sku': product.sku.isEmpty ? null : product.sku,
            'purchase_price': product.purchasePrice,
            'sale_price': product.salePrice,
            'stock_alert_threshold': product.alertThreshold,
            'initial_quantity': product.quantity,
          },
        )).data!;
        final index = products.indexWhere((item) => item.id == product.id);
        final serverId = result['id'].toString();
        _serverProductIds[product.id] = serverId;
        final cart = Get.isRegistered<CartController>()
            ? Get.find<CartController>()
            : null;
        final cartQuantity = cart?.quantities.remove(product.id);
        if (index >= 0) {
          products[index] = product.copyWith(
            id: serverId,
            quantity: _asInt(result['quantity']),
          );
        }
        if (cartQuantity != null) cart?.quantities[serverId] = cartQuantity;
        await _uploadImage(serverId, product);
        await remote.loadFromServer();
        return serverId;
      } else {
        result = (await api.dio.patch<Map<String, dynamic>>(
          '${api.merchantPath}/products/${product.id}',
          data: {
            'name': product.name,
            'category_id': categoryId,
            'sku': product.sku.isEmpty ? null : product.sku,
            'purchase_price': product.purchasePrice,
            'sale_price': product.salePrice,
            'stock_alert_threshold': product.alertThreshold,
          },
        )).data!;
        final delta = product.quantity - previous.quantity;
        if (delta != 0) {
          await api.dio.post<void>(
            '${api.merchantPath}/stock/movements',
            data: {
              'product_id': product.id,
              'movement_type': delta > 0 ? 'entry' : 'exit',
              'quantity': delta.abs(),
              'note': 'Ajustement depuis la fiche produit',
            },
          );
        }
        if (product.imagePath != previous.imagePath ||
            product.imageBytes != null) {
          if (product.imageBytes == null &&
              product.imagePath == null &&
              previous.imagePath != null) {
            await _deleteImage(product.id, previous.imagePath!);
          } else {
            await _uploadImage(product.id, product);
          }
        }
      }
      await remote.loadFromServer();
      return product.id;
    } on DioException catch (e) {
      if (e.response == null) {
        final queue = Get.find<OfflineSyncService>();
        var categoryId = remote.categoryIds[product.category];
        if (categoryId == null &&
            product.category.isNotEmpty &&
            product.category != 'Sans catégorie') {
          categoryId = await queue.enqueue('category.create', {
            'name': product.category,
          });
          remote.categoryIds[product.category] = categoryId;
          if (!categories.contains(product.category)) {
            categories.add(product.category);
          }
        }
        if (previous == null) {
          final id = await queue.enqueue('product.create', {
            'name': product.name,
            'category_id': categoryId,
            'sku': product.sku.isEmpty ? null : product.sku,
            'description': product.description,
            'purchase_price': product.purchasePrice,
            'sale_price': product.salePrice,
            'stock_alert_threshold': product.alertThreshold,
            'initial_quantity': product.quantity,
          });
          _serverProductIds[product.id] = id;
          final index = products.indexWhere((item) => item.id == product.id);
          if (index >= 0) products[index] = product.copyWith(id: id);
          _pendingProductCreates.remove(product.id);
          await _keepImageLocally(id, product, null);
          return id;
        }
        if (RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(product.id)) {
          await queue.enqueue('product.update', {
            'product_id': product.id,
            'name': product.name,
            'category_id': categoryId,
            'sku': product.sku.isEmpty ? null : product.sku,
            'description': product.description,
            'purchase_price': product.purchasePrice,
            'sale_price': product.salePrice,
            'stock_alert_threshold': product.alertThreshold,
          });
          final delta = product.quantity - previous.quantity;
          if (delta != 0) {
            await queue.enqueue('stock.movement', {
              'product_id': product.id,
              'movement_type': delta > 0 ? 'entry' : 'exit',
              'quantity': delta.abs(),
              'note': 'Ajustement depuis la fiche produit',
            });
          }
          await _keepImageLocally(product.id, product, previous);
          return product.id;
        }
      }
      Get.snackbar('Produit non synchronisé', _detail(e));
      await remote.loadFromServer();
      return null;
    } catch (e) {
      Get.snackbar('Produit non synchronisé', e.toString());
      await remote.loadFromServer();
      return null;
    }
  }

  static const _images = ProductImageStore();

  /// Garde la photo sur l’appareil en attendant le serveur.
  Future<void> _keepImageLocally(
    String id,
    Product product,
    Product? previous,
  ) async {
    final bytes = product.imageBytes;
    if (bytes != null) {
      final kept = await _images.save(
        id,
        bytes,
        product.imageFilename ?? 'photo.png',
      );
      if (!kept) {
        Get.snackbar(
          'Photo non gardée',
          'L’image est trop lourde pour être conservée sur cet appareil.',
        );
      }
    } else if (product.imagePath == null &&
        (previous?.imageBytes != null || previous?.imagePath != null)) {
      await _images.delete(id);
    }
  }

  /// Remet les photos gardées sur l’appareil après un redémarrage.
  Future<void> restoreLocalImages() async {
    for (final product in products.toList()) {
      if (product.imageBytes != null || product.imagePath != null) continue;
      final image = await _images.read(product.id);
      if (image == null) continue;
      final index = products.indexWhere((item) => item.id == product.id);
      if (index < 0) continue;
      products[index] = products[index].copyWith(
        imageBytes: image.bytes,
        imageFilename: image.filename,
      );
    }
  }

  Future<void> _uploadImage(String productId, Product product) async {
    final path = product.imagePath;
    final filename =
        product.imageFilename ?? path?.split('/').last ?? 'image.png';
    if (product.imageBytes == null &&
        (path == null ||
            path.isEmpty ||
            path.startsWith('/') ||
            path.startsWith('http'))) {
      return;
    }
    final extension = filename.toLowerCase().split('.').last;
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'webp' => MediaType('image', 'webp'),
      _ => MediaType('image', 'png'),
    };
    await ApiClient.instance.dio.post<void>(
      '${ApiClient.instance.merchantPath}/products/$productId/images',
      data: FormData.fromMap({
        'file': product.imageBytes != null
            ? MultipartFile.fromBytes(
                product.imageBytes!,
                filename: filename,
                contentType: contentType,
              )
            : await MultipartFile.fromFile(
                path!,
                filename: filename,
                contentType: contentType,
              ),
      }),
    );
  }

  Future<void> _deleteImage(String productId, String imageUrl) async {
    final imageId = imageUrl.split('/').last;
    await ApiClient.instance.dio.delete<void>(
      '${ApiClient.instance.merchantPath}/products/$productId/images/$imageId',
    );
  }

  bool deleteProduct(String id) {
    final product = products.firstWhereOrNull((item) => item.id == id);
    if (product == null || product.quantity > 0) return false;
    products.remove(product);
    unawaited(_archiveProduct(id));
    return true;
  }

  Future<void> _archiveProduct(String localId) async {
    // La création peut être encore en cours : attendre l’identifiant définitif.
    final id = await ensureRemoteProduct(localId);
    if (id == null) return;
    try {
      await ApiClient.instance.dio.delete<void>(
        '${ApiClient.instance.merchantPath}/products/$id',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('product.delete', {
          'product_id': id,
        });
        await _images.delete(id);
        return;
      }
      Get.snackbar('Produit non supprimé', _detail(e));
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  bool adjustProductStock(String id, int quantityDelta) {
    final index = products.indexWhere((product) => product.id == id);
    if (index == -1) return false;
    final product = products[index];
    final updatedQuantity = product.quantity + quantityDelta;
    if (updatedQuantity < 0) return false;
    products[index] = product.copyWith(quantity: updatedQuantity);
    return true;
  }

  bool addCategory(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty ||
        categories.any(
          (item) => item.toLowerCase() == normalized.toLowerCase(),
        )) {
      return false;
    }
    categories.add(normalized);
    unawaited(_createCategory(normalized));
    return true;
  }

  Future<void> _createCategory(String name) async {
    try {
      final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
        '${ApiClient.instance.merchantPath}/categories',
        data: {'name': name},
      );
      Get.find<RemoteDataController>().categoryIds[name] = response.data!['id']
          .toString();
    } on DioException catch (e) {
      if (e.response == null) {
        final id = await Get.find<OfflineSyncService>().enqueue(
          'category.create',
          {'name': name},
        );
        Get.find<RemoteDataController>().categoryIds[name] = id;
        return;
      }
      Get.snackbar('Catégorie non synchronisée', _detail(e));
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  bool renameCategory(String currentName, String newName) {
    final normalized = newName.trim();
    if (normalized.isEmpty ||
        categories.any(
          (item) =>
              item != currentName &&
              item.toLowerCase() == normalized.toLowerCase(),
        )) {
      return false;
    }
    final index = categories.indexOf(currentName);
    if (index == -1) return false;
    categories[index] = normalized;
    for (var i = 0; i < products.length; i++) {
      if (products[i].category == currentName) {
        products[i] = products[i].copyWith(category: normalized);
      }
    }
    if (selectedCategory.value == currentName) {
      selectedCategory.value = normalized;
    }
    unawaited(_renameRemoteCategory(currentName, normalized));
    return true;
  }

  Future<void> _renameRemoteCategory(String oldName, String newName) async {
    final remote = Get.find<RemoteDataController>();
    final id = remote.categoryIds[oldName];
    Future<void> enqueueRename() async {
      remote.categoryIds.remove(oldName);
      if (id != null) remote.categoryIds[newName] = id;
      await Get.find<OfflineSyncService>().enqueue('category.update', {
        'category_id': id,
        'old_name': oldName,
        'name': newName,
      });
    }

    // Les catégories par défaut n’ont pas d’identifiant en mode local.
    if (id == null && ApiClient.localOnlyMode) return enqueueRename();
    try {
      if (id == null) throw StateError('Catégorie introuvable sur le serveur.');
      await ApiClient.instance.dio.patch<void>(
        '${ApiClient.instance.merchantPath}/categories/$id',
        data: {'name': newName},
      );
      remote.categoryIds.remove(oldName);
      remote.categoryIds[newName] = id;
    } on DioException catch (e) {
      if (e.response == null) return enqueueRename();
      Get.snackbar('Catégorie non modifiée', _detail(e));
      await remote.loadFromServer();
    } catch (e) {
      Get.snackbar('Catégorie non modifiée', e.toString());
      await remote.loadFromServer();
    }
  }

  bool deleteCategory(String name) {
    if (categories.length <= 1 ||
        products.any((product) => product.category == name)) {
      return false;
    }
    final removed = categories.remove(name);
    if (selectedCategory.value == name) {
      selectedCategory.value = 'Toutes les catégories';
    }
    if (removed) unawaited(_deleteRemoteCategory(name));
    return removed;
  }

  Future<void> _deleteRemoteCategory(String name) async {
    final remote = Get.find<RemoteDataController>();
    final id = remote.categoryIds[name];
    Future<void> enqueueDelete() async {
      remote.categoryIds.remove(name);
      await Get.find<OfflineSyncService>().enqueue('category.delete', {
        'category_id': id,
        'name': name,
      });
    }

    // Les catégories par défaut n’ont pas d’identifiant en mode local.
    if (id == null && ApiClient.localOnlyMode) return enqueueDelete();
    try {
      if (id == null) throw StateError('Catégorie introuvable sur le serveur.');
      await ApiClient.instance.dio.delete<void>(
        '${ApiClient.instance.merchantPath}/categories/$id',
      );
      remote.categoryIds.remove(name);
    } on DioException catch (e) {
      if (e.response == null) return enqueueDelete();
      Get.snackbar('Catégorie non supprimée', _detail(e));
      await remote.loadFromServer();
    } catch (e) {
      Get.snackbar('Catégorie non supprimée', e.toString());
      await remote.loadFromServer();
    }
  }

  static String _detail(DioException error) {
    final data = error.response?.data;
    return data is Map && data['detail'] != null
        ? data['detail'].toString()
        : error.message ?? 'Vérifiez la connexion au serveur.';
  }

  static int _asInt(dynamic value) =>
      (num.tryParse(value.toString()) ?? 0).round();
}
