import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Another picture without the empty border around it.
@immutable
class CroppedImage extends ImageProvider<CroppedImage> {
  const CroppedImage(this.original);

  final ImageProvider original;

  @override
  Future<CroppedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    CroppedImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load());

  Future<ImageInfo> _load() async {
    final loaded = Completer<ImageInfo>();
    final stream = original.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) => loaded.isCompleted ? info.dispose() : loaded.complete(info),
      onError: (error, stack) {
        if (!loaded.isCompleted) loaded.completeError(error, stack);
      },
    );
    stream.addListener(listener);
    try {
      final info = await loaded.future;
      final image = info.image;
      final pixels = await image.toByteData();
      final inside = pixels == null
          ? null
          : contentOf(pixels, image.width, image.height);
      if (inside == null) return info;
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
          .drawImageRect(image, inside, Offset.zero & inside.size, Paint());
      final picture = recorder.endRecording();
      final cropped = await picture.toImage(
        inside.width.round(),
        inside.height.round(),
      );
      picture.dispose();
      info.dispose();
      return ImageInfo(image: cropped);
    } on Object {
      // So that "Try again" starts over.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    } finally {
      stream.removeListener(listener);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CroppedImage && other.original == original;

  @override
  int get hashCode => Object.hash(CroppedImage, original);
}

/// The part of a picture inside an even border, or null when there is none
/// worth removing.
@visibleForTesting
Rect? contentOf(ByteData rgba, int width, int height) {
  const tolerance = 24;
  // Every other pixel is enough to notice a line.
  const step = 2;
  final border = rgba.getUint32(0);

  bool same(int x, int y) {
    final pixel = rgba.getUint32((y * width + x) * 4);
    for (final shift in const [24, 16, 8]) {
      if (((pixel >> shift & 0xFF) - (border >> shift & 0xFF)).abs() >
          tolerance) {
        return false;
      }
    }
    return true;
  }

  // Specks of dust from scanning do not count.
  bool emptyRow(int y) {
    var other = 0;
    for (var x = 0; x < width; x += step) {
      if (!same(x, y)) other++;
    }
    return other <= width / step * .005;
  }

  var top = 0;
  while (top < height && emptyRow(top)) {
    top++;
  }
  if (top == height) return null; // An empty page.
  var bottom = height;
  while (bottom > top + 1 && emptyRow(bottom - 1)) {
    bottom--;
  }

  bool emptyColumn(int x) {
    var other = 0;
    for (var y = top; y < bottom; y += step) {
      if (!same(x, y)) other++;
    }
    return other <= (bottom - top) / step * .005;
  }

  var left = 0;
  while (left < width - 1 && emptyColumn(left)) {
    left++;
  }
  var right = width;
  while (right > left + 1 && emptyColumn(right - 1)) {
    right--;
  }

  // Leaves a little air, and small borders alone.
  const air = 6;
  final inside = Rect.fromLTRB(
    max(0, left - air).toDouble(),
    max(0, top - air).toDouble(),
    min(width, right + air).toDouble(),
    min(height, bottom + air).toDouble(),
  );
  final removed = 1 - inside.width * inside.height / (width * height);
  return removed < .01 ? null : inside;
}
