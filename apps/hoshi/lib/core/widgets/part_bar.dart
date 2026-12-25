import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// A thin bar with two parts: what is [done], and behind it how much there is
/// [soFar]. Both go from 0 to 1.
class PartBar extends StatelessWidget {
  const PartBar({
    super.key,
    required this.done,
    this.soFar = 0,
    this.height = 5,
    required this.soFarColor,
    required this.background,
  });

  final double done;
  final double soFar;
  final double height;
  final Color soFarColor;
  final Color background;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _part(context, soFar, soFarColor),
              _part(context, done, Theme.of(context).colorScheme.primary),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _part(BuildContext context, double size, Color color) =>
      TweenAnimationBuilder(
        tween: Tween(end: size.clamp(0.0, 1.0)),
        duration: Motion.of(context, Motion.glide),
        curve: Motion.settle,
        builder: (_, value, _) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: value,
          child: ColoredBox(color: color),
        ),
      );
}
