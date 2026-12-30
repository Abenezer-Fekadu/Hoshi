import 'dart:math';

import 'package:flutter/gestures.dart' show VelocityTracker;
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/motion.dart';
import 'reader_controller.dart';

/// Makes a long list larger or smaller with two fingers, around the point
/// between them.
///
/// The list gets as much room as can be seen of it: half as much when it is
/// twice as large, more when it is smaller. So it goes on scrolling as it
/// always does, to its very ends. Only what sticks out at its sides is moved
/// here, with the same finger that scrolls.
class StripZoom extends StatefulWidget {
  const StripZoom({
    super.key,
    required this.controller,
    required this.scroll,
    required this.axis,
    required this.reversed,
    required this.child,
    this.smallest = 1,
  });

  final ReaderController controller;

  /// Of the list in [child].
  final ScrollController scroll;
  final Axis axis;
  final bool reversed;

  /// 1 when it cannot be made smaller than it is.
  final double smallest;
  final Widget child;

  static const largest = 4.0;

  @override
  State<StripZoom> createState() => _StripZoomState();
}

class _StripZoomState extends State<StripZoom> with TickerProviderStateMixin {
  var _scale = 1.0;

  /// How far the middle was moved to the side.
  var _pan = 0.0;
  var _size = Size.zero;

  final _fingers = <int, Offset>{};
  var _pinching = false;

  /// How far a single finger went to the side, until it is clear that it means
  /// to.
  var _aside = 0.0;
  VelocityTracker? _speed;

  late final _change = AnimationController(vsync: this)..addListener(_onChange);
  var _from = 1.0, _to = 1.0;
  var _around = Offset.zero;

  late final Ticker _glide = createTicker(_onGlide);
  Simulation? _gliding;

  bool get _down => widget.axis == Axis.vertical;
  double get _length => _down ? _size.height : _size.width;
  double get _breadth => _down ? _size.width : _size.height;

  @override
  void initState() {
    super.initState();
    widget.controller
      ..onZoom = _zoomAt
      ..onZoomTo = _zoomTo;
    // Not while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.zoom.value = 1;
    });
  }

  @override
  void didUpdateWidget(StripZoom old) {
    super.didUpdateWidget(old);
    if (_scale < widget.smallest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _zoomTo(1);
      });
    }
  }

  @override
  void dispose() {
    if (widget.controller.onZoom == _zoomAt) {
      widget.controller
        ..onZoom = null
        ..onZoomTo = null;
    }
    _change.dispose();
    _glide.dispose();
    super.dispose();
  }

  double _along(Offset point) {
    final at = _down ? point.dy : point.dx;
    return widget.reversed ? _length - at : at;
  }

  double _across(Offset point) => (_down ? point.dx : point.dy) - _breadth / 2;

  double _within(double pan, double scale) {
    final most = max(0.0, _breadth * (scale - 1) / 2);
    return pan.clamp(-most, most);
  }

  /// What is at [from] moves to [to] and gets the size [scale].
  void _set(double scale, Offset from, Offset to) {
    final next = scale.clamp(widget.smallest, StripZoom.largest);
    final before = _scale;
    final pan = _across(to) - (_across(from) - _pan) / before * next;
    setState(() {
      _scale = next;
      _pan = _within(pan, next);
    });
    widget.controller.zoom.value = next;
    if (!widget.scroll.hasClients) return;
    final position = widget.scroll.position;
    final offset = position.pixels + _along(from) / before - _along(to) / next;
    // The end is somewhere else once more or less of the list can be seen.
    final end = position.maxScrollExtent + _length / before - _length / next;
    position.jumpTo(
      offset.clamp(
        position.minScrollExtent,
        max(position.minScrollExtent, end),
      ),
    );
  }

  void _onChange() {
    final part = Motion.settle.transform(_change.value);
    // Even steps for the eye.
    _set(_from * pow(_to / _from, part), _around, _around);
  }

  void _animate(double to, Offset around) {
    _stopGliding();
    _from = _scale;
    _to = to;
    _around = around;
    _change
      ..duration = Motion.of(context, Motion.standard)
      ..forward(from: 0).ignore();
  }

  void _zoomAt(Offset point) =>
      _animate((_scale - 1).abs() > .01 ? 1 : 2, point);

  void _zoomTo(double scale) => _animate(
    scale.clamp(widget.smallest, StripZoom.largest),
    _size.center(Offset.zero),
  );

  void _onDown(PointerDownEvent event) {
    _change.stop();
    _stopGliding();
    if (_fingers.isEmpty) {
      widget.controller.pinched = false;
      _aside = 0;
      _speed = VelocityTracker.withKind(event.kind);
    }
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length == 2) {
      widget.controller.pinched = true;
      setState(() => _pinching = true);
    }
  }

  static (Offset middle, double span) _of(Iterable<Offset> fingers) {
    final [a, b] = fingers.take(2).toList();
    return ((a + b) / 2, max(1, (a - b).distance));
  }

  void _onMove(PointerMoveEvent event) {
    if (!_fingers.containsKey(event.pointer)) return;
    if (_fingers.length > 1) {
      final (before, wide) = _of(_fingers.values);
      _fingers[event.pointer] = event.localPosition;
      final (after, wider) = _of(_fingers.values);
      _set(_scale * wider / wide, before, after);
      return;
    }
    _fingers[event.pointer] = event.localPosition;
    // What is left of a pinch does not move anything.
    if (_scale <= 1 || widget.controller.pinched) return;
    _speed?.addPosition(event.timeStamp, event.localPosition);
    final by = _down ? event.localDelta.dx : event.localDelta.dy;
    final before = _aside.abs();
    _aside += by;
    if (before < _slop && _aside.abs() < _slop) return;
    // It stays free from here on, also on the way back.
    _aside = _aside.sign * max(_slop, _aside.abs());
    setState(() => _pan = _within(_pan + by, _scale));
  }

  static const _slop = 8.0;

  void _onUp(PointerEvent event) {
    if (_fingers.remove(event.pointer) == null) return;
    if (_pinching && _fingers.length < 2) {
      setState(() => _pinching = false);
      // Nobody means 97%.
      if (_scale != 1 && (_scale - 1).abs() < .06) {
        _animate(1, _size.center(Offset.zero));
      }
      return;
    }
    if (_fingers.isNotEmpty ||
        widget.controller.pinched ||
        _scale <= 1 ||
        _aside.abs() < _slop) {
      return;
    }
    final speed = _speed?.getVelocity().pixelsPerSecond ?? Offset.zero;
    final across = _down ? speed.dx : speed.dy;
    if (across.abs() < 120 || MediaQuery.disableAnimationsOf(context)) return;
    _gliding = FrictionSimulation(.02, _pan, across.clamp(-4000, 4000));
    _glide.start().ignore();
  }

  void _onGlide(Duration time) {
    final at = time.inMicroseconds / Duration.microsecondsPerSecond;
    final wish = _gliding!.x(at);
    final pan = _within(wish, _scale);
    setState(() => _pan = pan);
    if (pan != wish || _gliding!.isDone(at)) _stopGliding();
  }

  void _stopGliding() {
    if (_glide.isActive) _glide.stop();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _size = constraints.biggest;
      // Smaller than the screen it has room at its sides, where a finger
      // scrolls it all the same.
      final breadth = _breadth / min(1, _scale);
      final length = _length / _scale;
      final room = _down ? Size(breadth, length) : Size(length, breadth);
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        child: ClipRect(
          child: OverflowBox(
            minWidth: room.width,
            maxWidth: room.width,
            minHeight: room.height,
            maxHeight: room.height,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translateByDouble(_down ? _pan : 0, _down ? 0 : _pan, 0, 1)
                ..scaleByDouble(_scale, _scale, 1, 1),
              child: ScrollConfiguration(
                // Two fingers do not scroll as well.
                behavior: ScrollConfiguration.of(context).copyWith(
                  physics: _pinching
                      ? const NeverScrollableScrollPhysics()
                      : null,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      );
    },
  );
}
