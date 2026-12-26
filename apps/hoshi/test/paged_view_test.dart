import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/preferences/settings.dart';
import 'package:hoshi/features/reader/paged_view.dart';
import 'package:hoshi/features/reader/pull_beyond.dart';
import 'package:hoshi/features/reader/reader_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

void main() {
  testWidgets('stepping back from the end returns to the last page', (
    tester,
  ) async {
    final controller = ReaderController(count: 3, page: 1);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PagedView(
          controller: controller,
          pages: [
            for (var i = 0; i < 3; i++) RemoteFile(Uri.parse('http://x/$i')),
          ],
          direction: ReaderDirection.rightToLeft,
          end: const Text('The end'),
        ),
      ),
    );
    Future<void> step(int by) async {
      controller.step(by);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await step(1);
    expect(controller.page, 2);
    expect(find.text('The end'), findsNothing);
    await step(1);
    expect(find.text('The end'), findsOneWidget);
    expect(controller.atEnd.value, isTrue);
    await step(-1);
    expect(controller.page, 2);
    expect(find.text('The end'), findsNothing);
    await step(-1);
    expect(controller.page, 1);
  });

  test('pages lie together like in a book', () {
    expect(spreadsOf(4, two: false, coverAlone: true), hasLength(4));
    expect(spreadsOf(4, two: true, coverAlone: true), [
      [0],
      [1, 2],
      [3],
    ]);
    expect(spreadsOf(3, two: true, coverAlone: false), [
      [0, 1],
      [2],
    ]);
  });

  testWidgets('two pages turn together and count as read', (tester) async {
    final controller = ReaderController(count: 5, page: 0);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PagedView(
          controller: controller,
          pages: [
            for (var i = 0; i < 5; i++) RemoteFile(Uri.parse('http://x/$i')),
          ],
          direction: ReaderDirection.leftToRight,
          two: true,
          end: const Text('The end'),
        ),
      ),
    );
    controller.step(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 1);
    controller.jumpTo(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 4);
  });

  testWidgets('pulling far enough past the end opens what follows', (
    tester,
  ) async {
    final opened = <String>[];
    for (final reversed in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(reversed),
          home: PullBeyond(
            axis: Axis.horizontal,
            reversed: reversed,
            next: 'Chapter 2',
            onNext: () => opened.add('next'),
            child: PageView(
              reverse: reversed,
              controller: PageController(initialPage: 1),
              children: const [Text('First'), Text('Last')],
            ),
          ),
        ),
      );
      final way = reversed ? 1.0 : -1.0;
      final page = find.byType(PageView);
      await tester.timedDrag(
        page,
        Offset(60 * way, 0),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      final finger = await tester.startGesture(tester.getCenter(page));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(20 * way, 0));
        await tester.pump();
      }
      expect(find.text('Let go to open it'), findsOneWidget);
      await finger.up();
      await tester.pumpAndSettle();
      expect(opened, ['next']);
      opened.clear();
      // The other way there is nothing.
      await tester.timedDrag(
        page,
        Offset(-300 * way, 0),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
    }
  });
}
