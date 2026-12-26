import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/preferences/settings.dart';
import 'page_image.dart';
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
    required this.pages,
    required this.direction,
    required this.end,
    this.two = false,
    this.coverAlone = true,
    this.turnWide = false,
    this.animate = true,
    this.crop = false,
    this.fitWidth = false,
    this.loadAhead = 2,
    this.onHold,
  });

  final ReaderController controller;
  final List<RemoteFile> pages;
  final ReaderDirection direction;

  /// Two pages next to each other.
  final bool two;
  final bool coverAlone;
  final bool turnWide;

  /// Whether pages slide when they are turned by tapping.
  final bool animate;

  final bool crop;
  final bool fitWidth;

  /// Pages to load before they are turned to.
  final int loadAhead;

  /// A page was pressed for longer.
  final ValueChanged<int>? onHold;

  /// Shown after the last page.
  final Widget end;

  @override
  State<PagedView> createState() => _PagedViewState();
}

class _PagedViewState extends State<PagedView> {
  late final _spreads = spreadsOf(
    widget.pages.length,
    two: widget.two,
    coverAlone: widget.coverAlone,
  );
  late final _pages = PageController(
    initialPage: _spreadOf(widget.controller.page),
  );
  late var _current = _spreadOf(widget.controller.page);
  final _zoom = TransformationController();
  var _zoomed = false;

  @override
  void initState() {
    super.initState();
    widget.controller
      ..onJump = _jump
      ..onStep = _step
      ..onZoom = _zoomAt;
    _zoom.addListener(() {
      final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preload(_current);
  }

  int _spreadOf(int page) => page >= widget.pages.length
      ? _spreads.length
      : _spreads.indexWhere((spread) => spread.contains(page));

  @override
  void dispose() {
    if (widget.controller.onJump == _jump) {
      widget.controller
        ..onJump = null
        ..onStep = null
        ..onZoom = null;
    }
    _pages.dispose();
    _zoom.dispose();
    super.dispose();
  }

  /// The page after the last one is [PagedView.end], so it can be a target.
  void _jump(int page) {
    if (page < 0 || page > widget.pages.length) return;
    _turnTo(_spreadOf(page));
  }

  void _turnTo(int page) {
    if (page < 0 || page > _spreads.length) return;
    final current = _pages.page?.round() ?? 0;
    if (widget.animate && (page - current).abs() == 1) {
      unawaited(
        _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        ),
      );
    } else {
      _pages.jumpToPage(page);
    }
  }

  /// Twice as large around a point, or back to normal.
  void _zoomAt(Offset point) => _zoom.value = _zoomed
      ? Matrix4.identity()
      : (Matrix4.identity()
          ..translateByDouble(-point.dx, -point.dy, 0, 1)
          ..scaleByDouble(2, 2, 1, 1));

  void _step(int by) => _turnTo((_pages.page?.round() ?? 0) + by);

  void _preload(int spread) {
    if (spread >= _spreads.length) return;
    final last = _spreads[spread].last;
    for (final file in widget.pages.skip(last + 1).take(widget.loadAhead)) {
      unawaited(
        precacheImage(
          readerImage(file, crop: widget.crop),
          context,
          onError: (_, _) {}, // Reported when the page itself is shown.
        ),
      );
    }
  }

  void _onTurned(int spread) {
    _zoom.value = Matrix4.identity();
    setState(() => _current = spread);
    final count = widget.pages.length;
    final atEnd = spread == _spreads.length;
    // Of two pages the first is where to go on, but the last one of the
    // chapter has been read as well.
    final pages = atEnd ? [count] : _spreads[spread];
    widget.controller.report(
      pages.contains(count - 1) ? count - 1 : pages.first,
      atEnd: atEnd,
    );
    _preload(spread);
  }

  Widget _page(int index, {Alignment alignment = Alignment.center}) =>
      GestureDetector(
        onLongPress: widget.onHold == null ? null : () => widget.onHold!(index),
        child: PageImage(
          file: widget.pages[index],
          crop: widget.crop,
          fitWidth:
              widget.fitWidth &&
              !widget.two &&
              widget.direction.axis == Axis.horizontal,
          turnWide: widget.turnWide && !widget.two,
          alignment: alignment,
        ),
      );

  Widget _spread(List<int> pages) {
    if (pages.length == 1) return _page(pages.single);
    final rightToLeft = widget.direction == ReaderDirection.rightToLeft;
    final [left, right] = rightToLeft ? pages.reversed.toList() : pages;
    // Together in the middle, like an open book.
    return Row(
      children: [
        Expanded(child: _page(left, alignment: Alignment.centerRight)),
        Expanded(child: _page(right, alignment: Alignment.centerLeft)),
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
    itemCount: _spreads.length + 1,
    itemBuilder: (context, index) {
      if (index == _spreads.length) return Center(child: widget.end);
      var content = _spread(_spreads[index]);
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
        child: content,
      );
    },
  );
}
