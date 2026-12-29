import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../core/api/api_client.dart';

/// Photos de produits gardées sur l’appareil tant que le serveur ne les a pas
/// reçues. Réduites à [maxSide] pixels : le stockage local est limité,
/// surtout dans un navigateur.
class ProductImageStore {
  const ProductImageStore();

  static const maxSide = 320;

  /// Au-delà, une image illisible n’est pas conservée.
  static const _rawLimit = 200 * 1024;

  ApiClient get _api => ApiClient.instance;

  Future<String> _key(String productId) async =>
      'boutik_faso.product_image.${await _api.accountId}.'
      '${await _api.merchantId}.$productId';

  /// Enregistre la photo ; renvoie `false` si elle n’a pas pu être gardée.
  Future<bool> save(String productId, Uint8List bytes, String filename) async {
    final small = await shrinkImage(bytes, maxSide: maxSide);
    if (small == null) return false;
    await _api.storage.write(
      key: await _key(productId),
      value: jsonEncode({'name': filename, 'data': base64Encode(small)}),
    );
    return true;
  }

  Future<({Uint8List bytes, String filename})?> read(String productId) async {
    final raw = await _api.storage.read(key: await _key(productId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return (
        bytes: base64Decode(json['data'].toString()),
        filename: json['name'].toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> get _removedKey async =>
      'boutik_faso.product_images_removed.${await _api.accountId}.'
      '${await _api.merchantId}';

  /// Photos retirées sans Internet, encore présentes sur le serveur :
  /// adresse de la photo par produit.
  Future<Map<String, String>> readRemoved() async {
    final raw = await _api.storage.read(key: await _removedKey);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, String>();
    } catch (_) {
      return {};
    }
  }

  Future<void> writeRemoved(Map<String, String> removed) async =>
      removed.isEmpty
      ? _api.storage.delete(key: await _removedKey)
      : _api.storage.write(key: await _removedKey, value: jsonEncode(removed));

  Future<void> delete(String productId) async =>
      _api.storage.delete(key: await _key(productId));

  /// Réduit une photo à [maxSide] pixels de côté, en PNG. Renvoie `null`
  /// si elle est illisible et trop lourde pour être gardée telle quelle.
  static Future<Uint8List?> shrinkImage(
    Uint8List bytes, {
    required int maxSide,
  }) async {
    try {
      final probe = await ui.instantiateImageCodec(bytes);
      final frame = await probe.getNextFrame();
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      probe.dispose();
      if (width <= maxSide && height <= maxSide && bytes.length <= _rawLimit) {
        return bytes;
      }
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: width >= height ? maxSide : null,
        targetHeight: width < height ? maxSide : null,
      );
      final resized = (await codec.getNextFrame()).image;
      final data = await resized.toByteData(format: ui.ImageByteFormat.png);
      resized.dispose();
      codec.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return bytes.length <= _rawLimit ? bytes : null;
    }
  }
}
