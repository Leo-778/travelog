import 'package:flutter/material.dart';

/// A valid source rectangle required by the iOS share sheet.
Rect sharePositionOriginFor(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is RenderBox &&
      renderObject.attached &&
      renderObject.hasSize) {
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (rect.width > 0 && rect.height > 0) return rect;
  }

  final size = MediaQuery.sizeOf(context);
  return Rect.fromLTWH(size.width / 2, size.height / 2, 1, 1);
}
