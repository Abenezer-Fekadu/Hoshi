import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import 'page_image.dart';
import 'reader_controller.dart';

/// All pages in one long strip.
///
/// The height of every page is known to the list, estimated until its image
/// has loaded. That lets us jump to any page and tell which one is being read
/// without building all of them.
class StripView extends StatefulWidget {
  const StripView({
    super.key,
    required this.controller,
    required this.pages,
    required this.end,
    this.maxWidth = 820,
    this.gap = 0,
    this.crop = false,
    this.loadAhead = 2,
    this.onHold,
  });

  final bool crop;

  /// Pages to load before they come into view.
  final int loadAhead;

  /// A page was pressed for longer.
  final ValueChanged<int>? onHold;

  final double maxWidth;

  /// Between two pages.
  final double gap;

  final ReaderController controller;
  final List<RemoteFile> pages;

  /// Shown after the last page.
  final Widget end;

  @override
  State<StripView> createState() => _StripViewState();
}

class _StripViewState extends State<StripView>
    with SingleTickerProviderStateMixin {
  static const _endHeight = 300.0;

  late final _ratios = List.filled(widget.pages.length, 1.45);
  ScrollController? _scroll;
  var _width = 0.0;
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
    final to = scroll.offset + widget.controller.speed.value * min(passed, .1);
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

  double _extent(int index) => index < _ratios.length
      ? _ratios[index] * _width + widget.gap
      : _endHeight;

  double _offsetOf(int page) =>
      _ratios.take(page).fold(0.0, (sum, r) => sum + r * _width + widget.gap);

  void _jump(int page) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients || page < 0) return;
    unawaited(
      scroll.animateTo(
        min(_offsetOf(page), scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      ),
    );
  }

  void _step(int by) => _jump(widget.controller.page + by);

  void _reportPage() {
    final position = _scroll!.position;
    // The page crossing a line two fifths of the way down is the current one.
    final line = position.pixels + position.viewportDimension * .4;
    var page = 0;
    var bottom = _extent(0);
    while (page < _ratios.length - 1 && bottom < line) {
      bottom += _extent(++page);
    }
    // The last page may be too short to ever reach the line.
    final atEnd = position.pixels >= position.maxScrollExtent - _endHeight / 2;
    widget.controller.report(atEnd ? _ratios.length - 1 : page, atEnd: atEnd);
    _preload();
  }

  int? _loadedFrom;

  void _preload() {
    final page = widget.controller.page;
    if (page == _loadedFrom) return;
    _loadedFrom = page;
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

  void _setRatio(int index, double ratio) {
    if (!mounted || (ratio - _ratios[index]).abs() < .001) return;
    final scroll = _scroll!;
    // Keep what is being read in place when a page above it changes height.
    final isAbove =
        scroll.hasClients && _offsetOf(index + 1) <= scroll.position.pixels;
    final change = (ratio - _ratios[index]) * _width;
    setState(() => _ratios[index] = ratio);
    if (isAbove) scroll.position.correctBy(change);
  }

  void _setWidth(double width) {
    if (width == _width) return;
    final scroll = _scroll;
    final scale = _width == 0 ? 1.0 : width / _width;
    _width = width;
    if (scroll == null) {
      _scroll = ScrollController(
        initialScrollOffset: _offsetOf(widget.controller.page),
      )..addListener(_reportPage);
    } else if (scroll.hasClients) {
      final target = scroll.offset * scale;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(target);
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _setWidth(min(constraints.maxWidth, widget.maxWidth));
      final margin = (constraints.maxWidth - _width) / 2;
      return ListView.builder(
        controller: _scroll,
        padding: EdgeInsets.symmetric(horizontal: margin),
        itemCount: widget.pages.length + 1,
        itemExtentBuilder: (index, _) => _extent(index),
        itemBuilder: (context, index) => index == widget.pages.length
            ? Center(child: widget.end)
            : Padding(
                key: ValueKey(index),
                padding: EdgeInsets.only(bottom: widget.gap),
                child: GestureDetector(
                  onLongPress: widget.onHold == null
                      ? null
                      : () => widget.onHold!(index),
                  child: PageImage(
                    file: widget.pages[index],
                    crop: widget.crop,
                    onSize: (ratio) => WidgetsBinding.instance
                        .addPostFrameCallback((_) => _setRatio(index, ratio)),
                  ),
                ),
              ),
      );
    },
  );
}
