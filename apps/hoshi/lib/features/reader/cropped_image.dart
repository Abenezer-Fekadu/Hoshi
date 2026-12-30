import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Another picture with something done to it. Equal when both are.
@immutable
abstract class EditedImage extends ImageProvider<EditedImage> {
  const EditedImage(this.original);

  final ImageProvider original;

  /// Null to leave [image] as it is.
  Future<ui.Image?> edit(ui.Image image);

  @override
  Future<EditedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    EditedImage key,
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
      final edited = await edit(info.image);
      if (edited == null) return info;
      info.dispose();
      return ImageInfo(image: edited);
    } on Object {
      // So that "Try again" starts over.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    } finally {
      stream.removeListener(listener);
    }
  }

  /// Forgets it, and what it was made from.
  Future<void> evictAll() async {
    if (original case final EditedImage original) {
      await original.evictAll();
    } else {
      await original.evict();
    }
    await evict();
  }

  static Future<ui.Image> _draw(
    Size size,
    void Function(Canvas canvas) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.round(),
      size.height.round(),
    );
    picture.dispose();
    return image;
  }
}

/// Another picture without the empty border around it.
class CroppedImage extends EditedImage {
  const CroppedImage(super.original);

  @override
  Future<ui.Image?> edit(ui.Image image) async {
    final pixels = await image.toByteData();
    final inside = pixels == null
        ? null
        : contentOf(pixels, image.width, image.height);
    if (inside == null) return null;
    return EditedImage._draw(
      inside.size,
      (canvas) => canvas.drawImageRect(
        image,
        inside,
        Offset.zero & inside.size,
        Paint(),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CroppedImage && other.original == original;

  @override
  int get hashCode => Object.hash(CroppedImage, original);
}

/// Another picture, with its two halves below each other when it is wide.
class SplitImage extends EditedImage {
  const SplitImage(super.original, {required this.rightFirst});

  final bool rightFirst;

  @override
  Future<ui.Image?> edit(ui.Image image) async {
    if (image.width <= image.height) return null;
    final half = Size(image.width / 2, image.height.toDouble());
    final left = Offset.zero & half, right = left.shift(Offset(half.width, 0));
    return EditedImage._draw(
      Size(half.width, half.height * 2),
      (canvas) => canvas
        ..drawImageRect(image, rightFirst ? right : left, left, Paint())
        ..drawImageRect(
          image,
          rightFirst ? left : right,
          left.shift(Offset(0, half.height)),
          Paint(),
        ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SplitImage &&
      other.original == original &&
      other.rightFirst == rightFirst;

  @override
  int get hashCode => Object.hash(SplitImage, original, rightFirst);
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
