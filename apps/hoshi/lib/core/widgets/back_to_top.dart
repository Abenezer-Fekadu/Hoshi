import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'floating.dart';
import 'motion.dart';

/// Leads back to the beginning of a page, or to [offset] in it.
void goToTop(
  BuildContext context,
  ScrollController controller, {
  double offset = 0,
}) {
  final position = controller.position;
  final target = offset.clamp(0.0, position.maxScrollExtent);
  // From far down, most of the way would only be a blur.
  final near = target + position.viewportDimension * 3;
  if (controller.offset > near) controller.jumpTo(near);
  controller.animateTo(
    target,
    duration: Motion.of(context, Motion.glide),
    curve: Motion.settle,
  );
}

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
                    onTap: () => goToTop(context, _controller),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    ],
  );
}
