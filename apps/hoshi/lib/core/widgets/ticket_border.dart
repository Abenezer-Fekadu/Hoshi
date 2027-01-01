import 'package:material_ui/material_ui.dart';

/// A rounded rectangle with a bite out of both sides, like a cinema ticket.
class TicketBorder extends OutlinedBorder {
  const TicketBorder({
    super.side,
    required this.radius,
    required this.stub,
    this.bite = 8,
  });

  final BorderRadius radius;

  /// How far above the foot the bites are.
  final double stub;
  final double bite;

  Path _path(Rect rect) {
    final y = rect.bottom - stub;
    Path hole(double x) =>
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: bite));
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(radius.toRRect(rect)),
      Path.combine(PathOperation.union, hole(rect.left), hole(rect.right)),
    );
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  TicketBorder copyWith({BorderSide? side}) => TicketBorder(
    side: side ?? this.side,
    radius: radius,
    stub: stub,
    bite: bite,
  );

  @override
  TicketBorder scale(double t) => TicketBorder(
    side: side.scale(t),
    radius: radius * t,
    stub: stub * t,
    bite: bite * t,
  );

  @override
  bool operator ==(Object other) =>
      other is TicketBorder &&
      other.side == side &&
      other.radius == radius &&
      other.stub == stub &&
      other.bite == bite;

  @override
  int get hashCode => Object.hash(side, radius, stub, bite);
}
