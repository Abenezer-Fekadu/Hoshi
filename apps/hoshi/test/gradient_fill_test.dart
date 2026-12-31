import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/widgets/gradient_fill.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('fills a large area, but works out its colours in a small one', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Center(
        child: SizedBox(
          width: 600,
          height: 500,
          child: GradientFill(
            LinearGradient(colors: [Colors.black, Colors.white]),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(GradientFill)), const Size(600, 500));
    // Beyond 256 points, some phones run out of numbers.
    final drawn = tester.renderObject<RenderBox>(find.byType(DecoratedBox));
    expect(drawn.size.longestSide, lessThan(256));
    expect(tester.getRect(find.byType(DecoratedBox)).size.width, 600);
  });
}
