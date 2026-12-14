import 'dart:io';

import 'package:flutter/widgets.dart';

Widget localProductImage(String path, BoxFit fit, Widget placeholder) =>
    Image.file(
      File(path),
      fit: fit,
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
