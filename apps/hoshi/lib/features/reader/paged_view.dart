import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/preferences/settings.dart';
import '../../core/widgets/motion.dart';
import 'book_turn.dart';
import 'page_image.dart';
import 'reader_chapter.dart';
import 'reader_controller.dart';

/// Which pages are shown together, when there are [count].
@visibleForTesting
List<List<int>> spreadsOf(
  int count, {
  required bool two,
  required bool coverAlone,
}) {
  if (!two) {
    return [
      for (var i = 0; i < count; i++) [i],
    ];
  }
  return [
    if (coverAlone && count > 0) [0],
    for (var i = coverAlone ? 1 : 0; i < count; i += 2)
      [i, if (i + 1 < count) i + 1],
  ];
}

/// One page at a time, or two, turned to the side or upwards, with pinch to
/// zoom.
class PagedView extends StatefulWidget {
  const PagedView({
    super.key,
    required this.controller,
    required this.chapters,
    required this.direction,
    required this.join,
    this.leading = false,
    this.cards = true,
    this.onBeginning,
    this.book = false,
    this.two = false,
    this.paper = Colors.black,
    this.coverAlone = true,
    this.turnWide = false,
    this.animate = true,
    this.crop = false,
    this.fitWidth = false,
    this.inverted = false,
    this.loadAhead = 2,
    this.onHold,
  });

  final ReaderController controller;

  /// Those that are open, one after the other.
  final List<ReaderChapter> chapters;
  final ReaderDirection direction;

  /// Two pages next to each other.
  final bool two;

  /// The colour around the pages.
  final Color paper;
  final bool coverAlone;
  final bool turnWide;

  /// Whether pages move when they are turned by tapping.
  final bool animate;

  final bool crop;
  final bool fitWidth;
  final bool inverted;

  /// Pages to load before they are turned to.
  final int loadAhead;

  /// A page was pressed for longer.
  final void Function(ReaderChapter chapter, int page)? onHold;

  /// Shown after the last page of a chapter, and before the first one when
  /// there is something [leading] up to it.
  final Widget Function(JoinItem join) join;
  final bool leading;

  /// Whether [join] also stands between two chapters that follow each other.
  final bool cards;

  /// What comes before the first page is about to be seen.
  final VoidCallback? onBeginning;

  /// Whether pages turn like those of a book. Only to the side.
  final bool book;

  @override
  State<PagedView> createState() => _PagedViewState();
}

class _PagedViewState extends State<PagedView>
    with SingleTickerProviderStateMixin {
  late List<ReaderItem> _items = _itemsNow();
  late final _pages = PageController(
    initialPage: _items.indexOfPage(
      widget.controller.chapter,
      widget.controller.page,
    ),
  );
  late var _current = _pages.initialPage;
  final _zoom = TransformationController();
  var _zoomed = false;

  @override
  void initState() {
    super.initState();
    widget.controller
      ..onJump = _jump
      ..onStep = _step
      ..onZoom = _zoomAt
      ..onZoomTo = _zoomTo;
    // Not while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.zoom.value = 1;
    });
    _zoom.addListener(() {
      final scale = _zoom.value.getMaxScaleOnAxis();
      widget.controller.zoom.value = scale;
      final zoomed = scale > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
    _pages.addListener(_onMoved);
  }

  List<ReaderItem> _itemsNow() => itemsOf(
    widget.chapters,
    leading: widget.leading,
    cards: widget.cards,
    spreads: (count) =>
        spreadsOf(count, two: widget.two, coverAlone: widget.coverAlone),
  );

  /// Stays with what is on screen when chapters are added before it.
  @override
  void didUpdateWidget(PagedView old) {
    super.didUpdateWidget(old);
    if (old.chapters == widget.chapters &&
        old.leading == widget.leading &&
        old.cards == widget.cards) {
      return;
    }
    final chapter = widget.controller.chapter;
    final before = _items.indexOfPage(chapter, 0);
    final seen = _items[_current].key;
    _items = _itemsNow();
    final by = _items.indexOfPage(chapter, 0) - before;
    _current = (_current + by).clamp(0, _items.length - 1);
    // Without a card there is a page in its place.
    if (_items[_current].key != seen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onTurned(_current);
      });
    }
    if (by == 0 || !_pages.hasClients) return;
    final position = _pages.position;
    position.correctPixels(position.pixels + by * position.viewportDimension);
  }

  void _onMoved() {
    if (widget.leading && _pages.page! < .98) widget.onBeginning?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preload(_current);
  }

  @override
  void dispose() {
    if (widget.controller.onJump == _jump) {
      widget.controller
        ..onJump = null
        ..onStep = null
        ..onZoom = null
        ..onZoomTo = null;
    }
    _pages.dispose();
    _zooming.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _jump(int page) {
    if (page < 0) return;
    _turnTo(_items.indexOfPage(widget.controller.chapter, page));
  }

  void _turnTo(int page) {
    if (page < 0 || page >= _items.length) return;
    final current = _pages.page?.round() ?? 0;
    if (widget.animate && (page - current).abs() == 1) {
      unawaited(
        _pages.animateToPage(
          page,
          // A fold crosses the whole screen, which takes a moment to see.
          duration: Duration(milliseconds: widget.book ? 420 : 220),
          curve: widget.book ? Curves.easeInOutCubic : Curves.easeOut,
        ),
      );
    } else {
      _pages.jumpToPage(page);
    }
  }

  late final AnimationController _zooming = AnimationController(vsync: this)
    ..addListener(() {
      final part = Motion.settle.transform(_zooming.value);
      _zoom.value = _zoomPath.transform(part);
    });
  var _zoomPath = Matrix4Tween();

  void _zoomAround(Offset point, double scale) {
    final now = _zoom.value.getMaxScaleOnAxis();
    final size = context.size ?? Size.zero;
    final at = _zoom.toScene(point);
    // Never past the edges of the page.
    double shift(double point, double at, double length) =>
        (point - at * scale).clamp(length * (1 - scale), 0);
    _zoomPath = Matrix4Tween(
      begin: _zoom.value.clone(),
      end: scale <= 1
          ? Matrix4.identity()
          : (Matrix4.identity()
              ..translateByDouble(
                shift(point.dx, at.dx, size.width),
                shift(point.dy, at.dy, size.height),
                0,
                1,
              )
              ..scaleByDouble(scale, scale, 1, 1)),
    );
    if (now == scale) return;
    _zooming
      ..duration = Motion.of(context, Motion.standard)
      ..forward(from: 0).ignore();
  }

  /// Twice as large around a point, or back to normal.
  void _zoomAt(Offset point) => _zoomAround(point, _zoomed ? 1 : 2);

  void _zoomTo(double scale) => _zoomAround(
    (context.size ?? Size.zero).center(Offset.zero),
    scale.clamp(1, 4),
  );

  void _step(int by) => _turnTo((_pages.page?.round() ?? 0) + by);

  void _preload(int index) {
    for (final file in _items.filesAfter(index).take(widget.loadAhead)) {
      unawaited(
        precacheImage(
          readerImage(file, crop: widget.crop),
          context,
          onError: (_, _) {}, // Reported when the page itself is shown.
        ),
      );
    }
  }

  void _onTurned(int index) {
    _zooming.stop();
    _zoom.value = Matrix4.identity();
    setState(() => _current = index);
    switch (_items[index]) {
      // Of two pages the first is where to go on, but the last one of the
      // chapter has been read as well.
      case PagesItem(:final chapter, :final pages):
        widget.controller.report(
          chapter,
          pages.contains(chapter.last) ? chapter.last : pages.first,
        );
      case final JoinItem join:
        widget.controller.reportJoin(join);
    }
    _preload(index);
  }

  Widget _page(
    ReaderChapter chapter,
    int index, {
    Alignment alignment = Alignment.center,
  }) => GestureDetector(
    onLongPress: widget.onHold == null
        ? null
        : () => widget.onHold!(chapter, index),
    child: PageImage(
      file: chapter.pages[index],
      number: index + 1,
      crop: widget.crop,
      inverted: widget.inverted,
      fitWidth:
          widget.fitWidth &&
          !widget.two &&
          widget.direction.axis == Axis.horizontal,
      turnWide: widget.turnWide && !widget.two,
      alignment: alignment,
    ),
  );

  Widget _spread(PagesItem item) {
    final PagesItem(:chapter, :pages) = item;
    if (pages.length == 1) return _page(chapter, pages.single);
    final rightToLeft = widget.direction == ReaderDirection.rightToLeft;
    final [left, right] = rightToLeft ? pages.reversed.toList() : pages;
    // Together in the middle, like an open book.
    return Row(
      children: [
        Expanded(child: _page(chapter, left, alignment: Alignment.centerRight)),
        Expanded(child: _page(chapter, right, alignment: Alignment.centerLeft)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _pages,
    scrollDirection: widget.direction.axis,
    reverse: widget.direction.reversed,
    // While zoomed in, dragging moves around the page instead of turning it.
    physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
    onPageChanged: _onTurned,
    itemCount: _items.length,
    findChildIndexCallback: (key) {
      final index = _items.indexWhere(
        (item) => item.key == (key as ValueKey).value,
      );
      return index < 0 ? null : index;
    },
    itemBuilder: (context, index) {
      final item = _items[index];
      final page = switch (item) {
        final JoinItem join => Center(child: widget.join(join)),
        final PagesItem pages => _content(index, pages),
      };
      return KeyedSubtree(
        key: ValueKey(item.key),
        child: widget.book && widget.direction.axis == Axis.horizontal
            ? BookTurn(
                pages: _pages,
                index: index,
                leftwards: widget.direction.reversed,
                // What lies below must not shine through.
                child: ColoredBox(color: widget.paper, child: page),
              )
            : page,
      );
    },
  );

  Widget _content(int index, PagesItem item) {
    var content = _spread(item);
    // A page that scrolls would keep the ones above and below out of reach.
    if (widget.fitWidth &&
        !widget.two &&
        widget.direction.axis == Axis.horizontal) {
      final page = content;
      content = LayoutBuilder(
        builder: (_, space) => SingleChildScrollView(
          physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: space.maxHeight),
            child: Center(child: page),
          ),
        ),
      );
    }
    return InteractiveViewer(
      // Only the page being read follows the zoom.
      transformationController: _current == index ? _zoom : null,
      maxScale: 4,
      minScale: 1,
      panEnabled: _zoomed,
      onInteractionStart: (_) => _zooming.stop(),
      child: content,
    );
  }
}
