import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import 'reader_chapter.dart';

/// Connects the page views, which know how to scroll, to the bars around them,
/// which know where the person wants to go.
class ReaderController extends ChangeNotifier {
  ReaderController({required this._chapter, required this._page});

  ReaderChapter _chapter;

  /// The chapter being read.
  ReaderChapter get chapter => _chapter;

  int get count => _chapter.pages.length;

  int _page;

  /// The page being read, from 0.
  int get page => _page;

  /// Set by whichever view is on screen. The page is one of [chapter].
  void Function(int page)? onJump;

  /// Moves from what is on screen, which may be the end of the chapter and
  /// not a page at all.
  void Function(int by)? onStep;

  /// Zooms in on a point, or out again. Only where pages can be zoomed.
  void Function(Offset point)? onZoom;

  /// The same around the middle, to a certain size.
  void Function(double scale)? onZoomTo;

  /// How large the pages are now. 1 is as they are laid out.
  final zoom = ValueNotifier<double>(1);

  /// Whether the last touch was one with two fingers, and so no tap.
  var pinched = false;

  /// How fast the strip moves by itself, in points a second. Zero for not at
  /// all.
  final speed = ValueNotifier<double>(0);

  /// Whether what is on screen is the end of the chapter, after its last page.
  final atEnd = ValueNotifier(false);

  @override
  void dispose() {
    atEnd.dispose();
    zoom.dispose();
    speed.dispose();
    super.dispose();
  }

  /// Called by a view when the person moves to another page.
  void report(ReaderChapter chapter, int page, {bool atEnd = false}) {
    this.atEnd.value = atEnd;
    final next = page.clamp(0, chapter.last);
    if (next == _page && chapter.id == _chapter.id) return;
    _chapter = chapter;
    _page = next;
    notifyListeners();
  }

  /// The same for what is between two chapters.
  void reportJoin(JoinItem join) {
    final chapter = join.sideOf(_chapter);
    final ended = chapter.id == join.before?.id;
    report(chapter, ended ? chapter.last : 0, atEnd: ended);
  }

  void jumpTo(int page) => onJump?.call(page);

  void step(int by) => onStep?.call(by);
}
