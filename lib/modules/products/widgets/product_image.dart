import 'package:flutter/material.dart';

import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import 'local_product_image_stub.dart'
    if (dart.library.io) 'local_product_image_io.dart'
    as local_image;

class ProductImage extends StatefulWidget {
  const ProductImage({
    required this.imagePath,
    required this.placeholder,
    this.imageBytes,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? imagePath;
  final Widget placeholder;
  final Uint8List? imageBytes;
  final BoxFit fit;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  /// Photos déjà reçues : une liste qui défile ne les redemande pas.
  static final _loaded = <String, Uint8List>{};
  static const _maxLoaded = 100;

  Future<Uint8List?>? _photo;

  @override
  void initState() {
    super.initState();
    _photo = _load();
  }

  @override
  void didUpdateWidget(ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) _photo = _load();
  }

  /// Photo privée de la boutique : lue avec la session, jamais en public.
  Future<Uint8List?> _load() async {
    final path = widget.imagePath;
    if (widget.imageBytes != null || path == null || !path.startsWith('/')) {
      return null;
    }
    final known = _loaded[path];
    if (known != null) return known;
    try {
      final response = await ApiClient.instance.dio.get<List<int>>(
        Uri.parse(ApiClient.baseUrl).resolve(path).toString(),
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = Uint8List.fromList(response.data ?? const []);
      if (_loaded.length >= _maxLoaded) _loaded.remove(_loaded.keys.first);
      return _loaded[path] = bytes;
    } on DioException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.imagePath;
    if (widget.imageBytes != null) {
      return Image.memory(widget.imageBytes!, fit: widget.fit);
    }
    if (path == null || path.isEmpty) return widget.placeholder;
    if (!path.startsWith('/') && !path.startsWith('http')) {
      return local_image.localProductImage(
        path,
        widget.fit,
        widget.placeholder,
      );
    }
    if (path.startsWith('http')) {
      return Image.network(
        path,
        fit: widget.fit,
        errorBuilder: (context, error, stackTrace) => widget.placeholder,
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _photo,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) return widget.placeholder;
        return Image.memory(
          bytes,
          fit: widget.fit,
          errorBuilder: (context, error, stackTrace) => widget.placeholder,
        );
      },
    );
  }
}
