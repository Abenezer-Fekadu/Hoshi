import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/features/reader/reader_controller.dart';
import 'package:hoshi/features/reader/strip_view.dart';
import 'package:material_ui/material_ui.dart';

import 'support/chapters.dart';

void main() {
  testWidgets('moves by itself, but not against a finger', (tester) async {
    final chapter = chapterOf(1, 4);
    final controller = ReaderController(chapter: chapter, page: 0);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: StripView(
          controller: controller,
          chapters: [chapter],
          join: (_) => const Text('The end'),
        ),
      ),
    );
    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    Future<void> wait(int frames) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await wait(10);
    expect(position().pixels, 0);
    controller.speed.value = 100;
    await wait(63);
    expect(position().pixels, closeTo(100, 8));

    final finger = await tester.startGesture(const Offset(200, 300));
    await finger.moveBy(const Offset(0, 60));
    await wait(1);
    final held = position().pixels;
    expect(held, lessThan(100));
    await wait(30);
    expect(position().pixels, held);
    await finger.up();
    await wait(60);
    expect(position().pixels, greaterThan(held));

    controller.speed.value = 100000;
    await wait(20);
    expect(find.text('The end'), findsOneWidget);
    expect((controller.page, controller.atEnd.value), (3, true));
    controller.speed.value = 0;
    await wait(20);
  });
}
