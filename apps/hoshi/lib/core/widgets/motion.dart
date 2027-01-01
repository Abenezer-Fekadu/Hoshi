import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../haptics.dart';

/// Timings and curves shared by the whole app, so that it moves as one.
/// Everything is quick to answer and slow only to settle.
abstract final class Motion {
  /// How the person wants it. Set by the app, for everything at once.
  static var pace = Pace.normal;

  static Duration get quick => _at(140);
  static Duration get standard => _at(260);
  static Duration get glide => _at(340);

  static Duration _at(int milliseconds) =>
      Duration(milliseconds: (milliseconds * pace.factor).round());

  static const settle = Curves.easeOutCubic;

  /// Goes slightly too far and comes back.
  static const spring = Cubic(.2, 1.3, .4, 1);

  /// Zero when the person has asked their device to reduce motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Something to tap that gives way under the finger and rises to the mouse.
/// Works with the keyboard and screen readers like any button.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    this.onLongPress,
    required this.child,
    this.label,
    this.selected,
    this.radius = 24,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  /// Read aloud in place of the contents.
  final String? label;
  final bool? selected;

  /// Of the outline that marks keyboard focus.
  final double radius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _pressed = false;
  var _hovered = false;
  var _focused = false;

  void _press(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final hold = widget.onLongPress;
    final onLongPress = hold == null
        ? null
        : () {
            Haptics.hold();
            hold();
          };
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap(),
          ),
        },
        onShowHoverHighlight: (on) => setState(() => _hovered = on),
        onShowFocusHighlight: (on) => setState(() => _focused = on),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onTap,
          onLongPress: onLongPress,
          onSecondaryTap: widget.onLongPress,
          child: AnimatedScale(
            scale: still
                ? 1
                : _pressed
                ? .95
                : _hovered
                ? 1.025
                : 1,
            duration: _pressed ? Motion.quick : Motion.standard,
            curve: _pressed ? Motion.settle : Motion.spring,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: context.corner(widget.radius),
                border: _focused
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 3,
                      )
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts its child into place once. [index] staggers neighbours.
class Entrance extends StatelessWidget {
  const Entrance({super.key, this.index = 0, required this.child});

  static const _step = 28;

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) ||
        !CardStyle.of(context).entrances) {
      return child;
    }
    final wait = (index.clamp(0, 10) * _step * Motion.pace.factor).round();
    final total = wait + Motion.glide.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: Motion.settle),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Swaps its child with a short cross-fade when the child's key changes.
class FadeSwitcher extends StatelessWidget {
  const FadeSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context, Motion.standard),
    reverseDuration: Motion.of(context, Motion.quick),
    switchInCurve: Motion.settle,
    child: child,
  );
}

/// A block that stands in for content on its way.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height, this.radius = 20});

  final double? width;
  final double? height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    lowerBound: .4,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller,
    child: Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: context.corner(widget.radius),
      ),
    ),
  );
}

/// Grows and shrinks with what is in it.
class Resizing extends StatelessWidget {
  const Resizing({super.key, this.alignment = Alignment.center, this.child});

  final AlignmentGeometry alignment;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context, Motion.standard);
    // Without any time, AnimatedSize would end before it has begun, which
    // Flutter does not allow in the middle of a layout.
    return duration == Duration.zero
        ? child ?? const SizedBox.shrink()
        : AnimatedSize(
            duration: duration,
            curve: Motion.settle,
            alignment: alignment,
            child: child,
          );
  }
}
