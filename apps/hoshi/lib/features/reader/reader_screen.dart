import 'dart:io';
import 'dart:math';
import 'dart:ui' show DisplayFeature, DisplayFeatureType;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Lets pages reach where the camera is, or gives that part back. Only Android
/// keeps it free by itself.
Future<void> drawAroundCamera(bool around) async {
  if (!Platform.isAndroid) return;
  await const MethodChannel('hoshi/screen')
      .invokeMethod<void>('aroundCamera', around);
}

/// How far a camera reaches into a screen of this [size], from the edge that
/// it is closest to.
EdgeInsets cameraInsets(Size size, List<DisplayFeature> features) {
  var insets = EdgeInsets.zero;
  for (final feature in features) {
    if (feature.type != DisplayFeatureType.cutout) continue;
    final Rect(:left, :top, :right, :bottom) = feature.bounds;
    final sides = [
      EdgeInsets.only(left: max(0, right)),
      EdgeInsets.only(top: max(0, bottom)),
      EdgeInsets.only(right: max(0, size.width - left)),
      EdgeInsets.only(bottom: max(0, size.height - top)),
    ]..sort((a, b) => a.collapsedSize.sum.compareTo(b.collapsedSize.sum));
    final side = sides.first;
    insets = EdgeInsets.fromLTRB(
      max(insets.left, side.left),
      max(insets.top, side.top),
      max(insets.right, side.right),
      max(insets.bottom, side.bottom),
    );
  }
  return insets;
}

extension on Size {
  double get sum => width + height;
}
