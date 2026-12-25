import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// Connects the page views, which know how to scroll, to the bars around them,
/// which know where the person wants to go.
class ReaderController extends ChangeNotifier {
  ReaderController({required this.count, required this._page});

  final int count;

  int _page;

  /// The page being read, from 0.
  int get page => _page;

  /// Set by whichever view is on screen.
  void Function(int page)? onJump;

  /// Moves from what is on screen, which may be the end of the chapter and
  /// not a page at all.
  void Function(int by)? onStep;

  /// Zooms in on a point, or out again. Only where pages can be zoomed.
  void Function(Offset point)? onZoom;

  /// How fast the strip moves by itself, in points a second. Zero for not at
  /// all.
  final speed = ValueNotifier<double>(0);

  /// Whether what is on screen is the end of the chapter, after its last page.
  final atEnd = ValueNotifier(false);

  @override
  void dispose() {
    atEnd.dispose();
    speed.dispose();
    super.dispose();
  }

  /// Called by a view when the person moves to another page.
  void report(int page, {bool atEnd = false}) {
    this.atEnd.value = atEnd;
    final next = page.clamp(0, count - 1);
    if (next == _page) return;
    _page = next;
    notifyListeners();
  }

  void jumpTo(int page) => onJump?.call(page);

  void step(int by) => onStep?.call(by);
}
