import 'dart:ui' show ColorFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

import '../../core/preferences/preferences.dart';

/// Turns black on white into white on black.
const invertedColors = ColorFilter.matrix([
  ...[-1.0, 0, 0, 0, 255],
  ...[0.0, -1, 0, 0, 255],
  ...[0.0, 0, -1, 0, 255],
  ...[0.0, 0, 0, 1, 0],
]);

/// How the person wants to see the pages and what is around them.
@immutable
class PageColors {
  const PageColors({
    this.brightness = 1,
    this.tint = Tint.none,
    this.strength = 0,
    this.gray = false,
  });

  PageColors.of(AppPreferences preferences)
    : this(
        brightness: preferences.get(Settings.pageBrightness),
        tint: preferences.get(Settings.pageTint),
        strength: preferences.get(Settings.tintStrength),
        gray: preferences.get(Settings.grayscale),
      );

  final double brightness;
  final Tint tint;

  /// Of the tint, from 0 to 1.
  final double strength;
  final bool gray;

  /// Nothing to do, which is quicker to draw.
  bool get isPlain => brightness == 1 && tint == Tint.none && !gray;

  /// What is left of red, green and blue.
  List<double> get _shares => [
    for (final share in [tint.color.r, tint.color.g, tint.color.b])
      brightness * (tint == Tint.none ? 1 : 1 - strength * (1 - share)),
  ];

  /// How bright the eye sees each of them.
  static const _seen = [.2126, .7152, .0722];

  ColorFilter get filter => ColorFilter.matrix([
    for (final (row, share) in _shares.indexed) ...[
      for (var column = 0; column < 3; column++)
        share *
            (gray
                ? _seen[column]
                : row == column
                ? 1
                : 0),
      0,
      0,
    ],
    ...[0, 0, 0, 1, 0],
  ]);

  /// [color] as it looks through the filter.
  Color of(Color color) {
    final [red, green, blue] = _shares;
    final parts = gray
        ? List.filled(
            3,
            color.r * _seen[0] + color.g * _seen[1] + color.b * _seen[2],
          )
        : [color.r, color.g, color.b];
    return Color.from(
      alpha: color.a,
      red: parts[0] * red,
      green: parts[1] * green,
      blue: parts[2] * blue,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PageColors &&
      other.brightness == brightness &&
      other.tint == tint &&
      other.strength == strength &&
      other.gray == gray;

  @override
  int get hashCode => Object.hash(brightness, tint, strength, gray);
}
