/// The contract between the app and anything that can supply anime or manga.
///
/// This package is pure Dart and knows nothing about JavaScript, HTTP or
/// Flutter. The app talks to [MediaSource]; how a source does its work is an
/// implementation detail of whoever provides it.
library;

export 'src/dates.dart';
export 'src/exceptions.dart';
export 'src/filters.dart';
export 'src/languages.dart';
export 'src/manifest.dart';
export 'src/media.dart';
export 'src/media_source.dart';
export 'src/reading_order.dart';
