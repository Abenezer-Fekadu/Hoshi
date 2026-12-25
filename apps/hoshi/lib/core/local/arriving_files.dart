import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

final _arriving = <String, Completer<void>>{};

/// Says that a file at [path] is being written. Whoever wants to show it waits
/// until [arrived] or [failed] is called.
void announce(String path) => _arriving.putIfAbsent(
  path,
  // Nobody may be waiting for it when it fails.
  () => Completer<void>()..future.ignore(),
);

void arrived(String path) => _arriving.remove(path)?.complete();

void failed(String path, Object error) =>
    _arriving.remove(path)?.completeError(error);

/// A picture in a file that may still be on its way out of an archive.
@immutable
class ArrivingImage extends ImageProvider<ArrivingImage> {
  const ArrivingImage(this.path);

  final String path;

  @override
  Future<ArrivingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ArrivingImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _load(decode),
    scale: 1,
    debugLabel: path,
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      await _arriving[path]?.future;
      if (await File(path).length() == 0) throw StateError('$path is empty');
      return await decode(await ui.ImmutableBuffer.fromFilePath(path));
    } on Object {
      // So that "Try again" starts over.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ArrivingImage && other.path == path;

  @override
  int get hashCode => path.hashCode;
}
