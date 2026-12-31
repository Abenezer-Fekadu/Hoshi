import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/settings.dart';
import '../../core/widgets/motion.dart';
import 'page_image.dart';
import 'reader_chapter.dart';
import 'reader_controller.dart';
import 'strip_zoom.dart';

/// All pages after each other, in one long strip.
///
/// The length of every page is known to the list, estimated until its image
/// has loaded. That lets us jump to any page and tell which one is being read
/// without building all of them.
class StripView extends StatefulWidget {
  const StripView({
    super.key,
    required this.controller,
    required this.chapters,
    required this.join,
    this.leading = false,
    this.cards = true,
    this.onBeginning,
    this.maxWidth = 820,
    this.gap = 0,
    this.margins = 0,
    this.zoomOut = true,
    this.split = SplitWide.never,
    this.inverted = false,
    this.crop = false,
    this.loadAhead = 2,
    this.onHold,
    this.direction = ReaderDirection.down,
    this.whole = false,
    this.closeUp = true,
  });

  final ReaderDirection direction;

  /// Keeps every page small enough to see all of it.
  final bool whole;

  /// Leaves no room around pages that are smaller than the screen. Only when
  /// they are [whole].
  final bool closeUp;

  final bool crop;

  /// Pages to load before they come into view.
  final int loadAhead;

  /// A page was pressed for longer.
  final void Function(ReaderChapter chapter, int page)? onHold;

  final double maxWidth;

  /// Left free at each side, as a share of the width.
  final double margins;

  /// Whether two fingers also make it smaller than the screen.
  final bool zoomOut;
  final SplitWide split;
  final bool inverted;

  /// Between two pages.
  final double gap;

  final ReaderController controller;

  /// Those that are open, one after the other.
  final List<ReaderChapter> chapters;

  /// Shown after the last page of a chapter, and before the first one when
  /// there is something [leading] up to it.
  final Widget Function(JoinItem join) join;
  final bool leading;

  /// Whether [join] also stands between two chapters that follow each other.
  final bool cards;

  /// What comes before the first page is about to be seen.
  final VoidCallback? onBeginning;

  @override
  State<StripView> createState() => _StripViewState();
}

class _StripViewState extends State<StripView>
    with SingleTickerProviderStateMixin {
  static const _joinLength = 300.0;

  late List<ReaderItem> _items = _itemsNow();

  /// How high each page is for its width, by chapter.
  final _ratios = <String, List<double>>{};
  ScrollController? _scroll;

  /// Across the direction the pages go, and along it.
  var _width = 0.0;
  var _view = 0.0;

  bool get _down => widget.direction.axis == Axis.vertical;
  late final Ticker _ticker;
  var _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller
      ..onJump = _jump
      ..onStep = _step;
    _ticker = createTicker(_move);
    widget.controller.speed.addListener(_onSpeed);
    _onSpeed();
  }

  List<ReaderItem> _itemsNow() =>
      itemsOf(widget.chapters, leading: widget.leading, cards: widget.cards);

  /// Stays with what is on screen when chapters are added before it.
  @override
  void didUpdateWidget(StripView old) {
    super.didUpdateWidget(old);
    if (old.chapters == widget.chapters &&
        old.leading == widget.leading &&
        old.cards == widget.cards) {
      return;
    }
    final chapter = widget.controller.chapter;
    final before = _offsetOf(_items.indexOfPage(chapter, 0));
    _items = _itemsNow();
    final by = _offsetOf(_items.indexOfPage(chapter, 0)) - before;
    final scroll = _scroll;
    if (by != 0 && scroll != null && scroll.hasClients) {
      scroll.position.correctBy(by);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preload();
  }

  void _onSpeed() {
    final moves = widget.controller.speed.value > 0;
    if (moves == _ticker.isActive) return;
    _last = Duration.zero;
    moves ? _ticker.start().ignore() : _ticker.stop();
  }

  void _move(Duration time) {
    final passed =
        (time - _last).inMicroseconds / Duration.microsecondsPerSecond;
    _last = time;
    final scroll = _scroll;
    // Whatever the person does goes first, also while it rolls out.
    if (scroll == null ||
        !scroll.hasClients ||
        scroll.position.isScrollingNotifier.value) {
      return;
    }
    // As fast for the eye when it is larger.
    final speed = widget.controller.speed.value / widget.controller.zoom.value;
    final to = scroll.offset + speed * min(passed, .1);
    scroll.jumpTo(min(to, scroll.position.maxScrollExtent));
  }

  @override
  void dispose() {
    widget.controller.speed.removeListener(_onSpeed);
    _ticker.dispose();
    if (widget.controller.onJump == _jump) {
      widget.controller
        ..onJump = null
        ..onStep = null;
    }
    _scroll?.dispose();
    super.dispose();
  }

  double _length(double ratio) {
    if (widget.whole && !widget.closeUp) return _view;
    final length = _down ? ratio * _width : _width / ratio;
    return widget.whole ? min(length, _view) : length;
  }

  List<double> _ratiosOf(ReaderChapter chapter) => _ratios.putIfAbsent(
    chapter.id,
    () => List.filled(chapter.pages.length, 1.45),
  );

  double _extent(int index) => switch (_items[index]) {
    PagesItem(:final chapter, :final pages) =>
      _length(_ratiosOf(chapter)[pages.single]) + widget.gap,
    JoinItem() => _joinLength,
  };

  double _offsetOf(int index) {
    var offset = 0.0;
    for (var i = 0; i < index; i++) {
      offset += _extent(i);
    }
    return offset;
  }

  /// What is [offset] from the beginning.
  int _itemAt(double offset) {
    var index = 0;
    var bottom = _extent(0);
    while (index < _items.length - 1 && bottom < offset) {
      bottom += _extent(++index);
    }
    return index;
  }

  int get _here =>
      _items.indexOfPage(widget.controller.chapter, widget.controller.page);

  void _jump(int page) {
    if (page < 0) return;
    _goTo(_items.indexOfPage(widget.controller.chapter, page));
  }

  void _goTo(int index) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    unawaited(
      scroll.animateTo(
        min(_offsetOf(index), scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      ),
    );
  }

  /// To the next page or the one before, also in another chapter.
  void _step(int by) {
    if (!widget.whole) return _scrollBy(by);
    var index = _here + by;
    if (index < 0 || index >= _items.length) return;
    if (_items[index] is JoinItem &&
        index + by >= 0 &&
        index + by < _items.length) {
      index += by;
    }
    _goTo(index);
  }

  /// Pages of a long strip can be higher than the screen, so it moves by a
  /// good part of what is seen.
  void _scrollBy(int by) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    final ScrollPosition(:pixels, :viewportDimension) = scroll.position;
    // From where it is going when somebody taps faster than it moves.
    final from = scroll.position.isScrollingNotifier.value
        ? _heading ?? pixels
        : pixels;
    final to = (from + by * viewportDimension * .8).clamp(
      scroll.position.minScrollExtent,
      scroll.position.maxScrollExtent,
    );
    _heading = to;
    unawaited(
      scroll.animateTo(
        to,
        duration: Motion.of(context, Motion.glide),
        curve: Motion.settle,
      ),
    );
  }

  double? _heading;

  void _reportPage() {
    final position = _scroll!.position;
    // The page crossing a line two fifths of the way down is the current one.
    final line = position.pixels + position.viewportDimension * .4;
    // The last page may be too short to ever reach the line.
    final atEnd = position.pixels >= position.maxScrollExtent - _joinLength / 2;
    switch (_items[atEnd ? _items.length - 1 : _itemAt(line)]) {
      case PagesItem(:final chapter, :final pages):
        widget.controller.report(chapter, pages.single);
      case final JoinItem join:
        widget.controller.reportJoin(join);
    }
    if (widget.leading && position.pixels < _joinLength - 30) {
      widget.onBeginning?.call();
    }
    _preload();
  }

  (String, int)? _loadedFrom;

  void _preload() {
    final from = (widget.controller.chapter.id, widget.controller.page);
    if (from == _loadedFrom) return;
    _loadedFrom = from;
    for (final file in _items.filesAfter(_here).take(widget.loadAhead)) {
      unawaited(
        precacheImage(
          readerImage(file, crop: widget.crop, split: widget.split),
          context,
          onError: (_, _) {}, // Reported when the page itself is shown.
        ),
      );
    }
  }

  void _setRatio(ReaderChapter chapter, int page, double ratio) {
    final ratios = _ratiosOf(chapter);
    if (!mounted || (ratio - ratios[page]).abs() < .001) return;
    final scroll = _scroll!;
    final index = _items.indexOfPage(chapter, page);
    // Keep what is being read in place when a page above it changes height.
    final isAbove =
        index >= 0 &&
        scroll.hasClients &&
        _offsetOf(index + 1) <= scroll.position.pixels;
    final change = _length(ratio) - _length(ratios[page]);
    setState(() => ratios[page] = ratio);
    if (isAbove) scroll.position.correctBy(change);
  }

  void _setSize(double width, double view) {
    final wider = width != _width;
    final longer = view != _view && widget.whole;
    if (!wider && !longer) {
      _view = view;
      return;
    }
    final scroll = _scroll;
    // Where one is in a page that is higher than the screen.
    var index = _here, part = 0.0;
    if (scroll != null && scroll.hasClients && !widget.whole) {
      index = _itemAt(scroll.offset);
      part = (scroll.offset - _offsetOf(index)) / _extent(index);
    }
    _view = view;
    _width = width;
    if (scroll == null) {
      _scroll = ScrollController(initialScrollOffset: _offsetOf(index))
        ..addListener(_reportPage);
    } else if (scroll.hasClients) {
      final target = _offsetOf(index) + part * _extent(index);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(target);
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final across = _down ? constraints.maxWidth : constraints.maxHeight;
      _setSize(
        _down && !widget.whole
            ? min(across * (1 - 2 * widget.margins), widget.maxWidth)
            : across,
        _down ? constraints.maxHeight : constraints.maxWidth,
      );
      return StripZoom(
        controller: widget.controller,
        scroll: _scroll!,
        axis: widget.direction.axis,
        reversed: widget.direction.reversed,
        smallest: widget.zoomOut ? .5 : 1,
        child: LayoutBuilder(builder: (_, room) => _list(room)),
      );
    },
  );

  Widget _list(BoxConstraints room) {
    final margin = ((_down ? room.maxWidth : room.maxHeight) - _width) / 2;
    return ListView.builder(
      controller: _scroll,
      scrollDirection: widget.direction.axis,
      reverse: widget.direction.reversed,
      padding: _down
          ? EdgeInsets.symmetric(horizontal: margin)
          : EdgeInsets.symmetric(vertical: margin),
      itemCount: _items.length,
      itemExtentBuilder: (index, _) =>
          index < _items.length ? _extent(index) : null,
      findChildIndexCallback: (key) {
        final index = _items.indexWhere(
          (item) => item.key == (key as ValueKey).value,
        );
        return index < 0 ? null : index;
      },
      itemBuilder: (context, index) => switch (_items[index]) {
        final JoinItem join => Center(
          key: ValueKey(join.key),
          child: widget.join(join),
        ),
        final PagesItem item => Padding(
          key: ValueKey(item.key),
          padding: switch (widget.direction) {
            ReaderDirection.down => EdgeInsets.only(bottom: widget.gap),
            ReaderDirection.up => EdgeInsets.only(top: widget.gap),
            ReaderDirection.leftToRight => EdgeInsets.only(right: widget.gap),
            ReaderDirection.rightToLeft => EdgeInsets.only(left: widget.gap),
          },
          child: GestureDetector(
            onLongPress: widget.onHold == null
                ? null
                : () => widget.onHold!(item.chapter, item.pages.single),
            child: PageImage(
              file: item.chapter.pages[item.pages.single],
              number: item.pages.single + 1,
              crop: widget.crop,
              split: widget.split,
              inverted: widget.inverted,
              onSize: (ratio) => WidgetsBinding.instance.addPostFrameCallback(
                (_) => _setRatio(item.chapter, item.pages.single, ratio),
              ),
            ),
          ),
        ),
      },
    );
  }
}
