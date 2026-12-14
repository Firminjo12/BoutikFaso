import 'package:flutter/material.dart';

import 'dart:typed_data';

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
  Future<String?>? _token;

  @override
  void initState() {
    super.initState();
    _token = ApiClient.instance.accessToken;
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
    return FutureBuilder<String?>(
      future: _token,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return widget.placeholder;
        final url = path.startsWith('http')
            ? path
            : '${ApiClient.baseUrl}$path';
        return Image.network(
          url,
          headers: {'Authorization': 'Bearer ${snapshot.data}'},
          fit: widget.fit,
          errorBuilder: (context, error, stackTrace) => widget.placeholder,
        );
      },
    );
  }
}
