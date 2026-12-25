import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import 'page_image.dart';
import 'reader_controller.dart';

/// One page at a time, turned sideways, with pinch to zoom.
class PagedView extends StatefulWidget {
  const PagedView({
    super.key,
    required this.controller,
    required this.pages,
    required this.rightToLeft,
    required this.end,
    this.animate = true,
    this.crop = false,
    this.fitWidth = false,
    this.loadAhead = 2,
    this.onHold,
  });

  final ReaderController controller;
  final List<RemoteFile> pages;
  final bool rightToLeft;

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
  late final _pages = PageController(initialPage: widget.controller.page);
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
    _preload(widget.controller.page);
  }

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

  void _step(int by) => _jump((_pages.page?.round() ?? 0) + by);

  void _preload(int page) {
    for (final file in widget.pages.skip(page + 1).take(widget.loadAhead)) {
      unawaited(
        precacheImage(
          readerImage(file, crop: widget.crop),
          context,
          onError: (_, _) {}, // Reported when the page itself is shown.
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _pages,
    reverse: widget.rightToLeft,
    // While zoomed in, dragging moves around the page instead of turning it.
    physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
    onPageChanged: (page) {
      _zoom.value = Matrix4.identity();
      widget.controller.report(page, atEnd: page == widget.pages.length);
      _preload(page);
    },
    itemCount: widget.pages.length + 1,
    itemBuilder: (context, index) {
      if (index == widget.pages.length) return Center(child: widget.end);
      Widget image = PageImage(
        file: widget.pages[index],
        crop: widget.crop,
        fitWidth: widget.fitWidth,
      );
      if (widget.fitWidth) {
        final page = image;
        image = LayoutBuilder(
          builder: (_, space) => SingleChildScrollView(
            physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: space.maxHeight),
              child: Center(child: page),
            ),
          ),
        );
      }
      return ListenableBuilder(
        listenable: widget.controller,
        // Only the page being read follows the zoom.
        builder: (context, child) => InteractiveViewer(
          transformationController: widget.controller.page == index
              ? _zoom
              : null,
          maxScale: 4,
          minScale: 1,
          panEnabled: _zoomed,
          child: child!,
        ),
        child: GestureDetector(
          onLongPress: widget.onHold == null
              ? null
              : () => widget.onHold!(index),
          child: image,
        ),
      );
    },
  );
}
