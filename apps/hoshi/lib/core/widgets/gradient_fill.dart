import 'package:material_ui/material_ui.dart';

/// Fills an area of any size with a [gradient].
///
/// Some graphics drivers count with small numbers. In an area longer than 256
/// points, the colours then jump to the last one, which leaves a hard edge. So
/// this draws a small one and stretches it.
class GradientFill extends StatelessWidget {
  const GradientFill(this.gradient, {super.key});

  final Gradient gradient;

  static const _side = 100.0;

  /// The same for a [Canvas].
  static void paint(Canvas canvas, Size size, Gradient gradient) {
    const small = Rect.fromLTWH(0, 0, _side, _side);
    canvas
      ..save()
      ..scale(size.width / _side, size.height / _side)
      ..drawRect(small, Paint()..shader = gradient.createShader(small))
      ..restore();
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.fill,
    child: SizedBox.square(
      dimension: _side,
      child: DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
    ),
  );
}
