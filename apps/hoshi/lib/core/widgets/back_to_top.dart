import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'floating.dart';
import 'motion.dart';

/// Adds a button to a long page that leads back to its beginning. It comes
/// after half a screen.
class BackToTop extends StatefulWidget {
  const BackToTop({super.key, required this.builder});

  /// Builds what scrolls, with the controller it has to use.
  final Widget Function(ScrollController controller) builder;

  @override
  State<BackToTop> createState() => _BackToTopState();
}

class _BackToTopState extends State<BackToTop> {
  late final _controller = ScrollController()..addListener(_look);
  final _isFar = ValueNotifier(false);

  void _look() {
    final position = _controller.position;
    _isFar.value = position.pixels > position.viewportDimension * .5;
  }

  void _goUp() {
    // From far down, most of the way would only be a blur.
    final near = _controller.position.viewportDimension * 3;
    if (_controller.offset > near) _controller.jumpTo(near);
    _controller.animateTo(
      0,
      duration: Motion.of(context, Motion.glide),
      curve: Motion.settle,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _isFar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: widget.builder(_controller)),
      Positioned(
        right: gutter,
        bottom: BottomClearance.of(context) - 12,
        child: ValueListenableBuilder(
          valueListenable: _isFar,
          builder: (context, isFar, _) => AnimatedSwitcher(
            duration: Motion.of(context, Motion.standard),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: isFar
                ? FloatingIconButton(
                    icon: Icons.arrow_upward_rounded,
                    label: 'Back to top',
                    onTap: _goUp,
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    ],
  );
}
