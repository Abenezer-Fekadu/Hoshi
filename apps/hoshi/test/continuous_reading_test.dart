import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/preferences/settings.dart';
import 'package:hoshi/features/reader/paged_view.dart';
import 'package:hoshi/features/reader/reader_chapter.dart';
import 'package:hoshi/features/reader/reader_controller.dart';
import 'package:hoshi/features/reader/strip_view.dart';
import 'package:material_ui/material_ui.dart';

import 'support/chapters.dart';

void main() {
  test('finds pages among chapters', () {
    final two = chapterOf(2, 3), three = chapterOf(3, 2);
    final items = itemsOf([two, three], leading: true);
    expect(items, hasLength(8));
    expect(items.indexOfPage(two, 0), 1);
    expect(items.indexOfPage(two, 3), 4);
    expect(items.indexOfPage(three, 1), 6);
    expect(items.filesAfter(3).map((file) => file.url.path), ['/3/0', '/3/1']);
    final spreads = itemsOf(
      [two],
      leading: false,
      spreads: (count) => spreadsOf(count, two: true, coverAlone: true),
    );
    expect(spreads.indexOfPage(two, 2), 1);
  });

  for (final strip in [true, false]) {
    testWidgets('chapters are added around what is read, '
        '${strip ? 'in a strip' : 'page by page'}', (tester) async {
      final [two, three, four] = [
        chapterOf(2, 4),
        chapterOf(3, 4),
        chapterOf(4, 4),
      ];
      final controller = ReaderController(chapter: three, page: 0);
      addTearDown(controller.dispose);
      var asked = 0;
      Widget join(JoinItem join) => Text(
        'from ${join.before?.id} to ${join.after?.id}',
        textDirection: TextDirection.ltr,
      );
      Future<void> show(List<ReaderChapter> chapters) => tester.pumpWidget(
        MaterialApp(
          home: strip
              ? StripView(
                  controller: controller,
                  chapters: chapters,
                  leading: true,
                  onBeginning: () => asked++,
                  join: join,
                )
              : PagedView(
                  controller: controller,
                  chapters: chapters,
                  direction: ReaderDirection.rightToLeft,
                  leading: true,
                  onBeginning: () => asked++,
                  book: true,
                  join: join,
                ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
      }

      Future<void> step(int by) async {
        controller.step(by);
        await settle();
      }

      (String, int) place() => (controller.chapter.id, controller.page);

      await show([three]);
      await settle();
      expect((place(), asked), (('3', 0), 0));
      expect(find.textContaining('from'), findsNothing);

      // Back to what comes before, which is there a moment later.
      await step(-1);
      expect(asked, greaterThan(0));
      expect(find.text('from null to 3'), findsOneWidget);
      expect(place(), ('3', 0));
      final where = tester.getCenter(find.text('from null to 3'));
      await show([two, three]);
      await tester.pump();
      expect(tester.getCenter(find.text('from 2 to 3')), where);
      await step(-1);
      expect(place(), ('2', 3));

      // And on through the next one.
      await show([two, three, four]);
      await settle();
      expect(place(), ('2', 3));
      final seen = <String>{};
      // A strip moves by most of a screen and not by a whole page.
      for (var i = 0; i < (strip ? 40 : 12); i++) {
        await step(1);
        seen.add(place().$1);
      }
      expect(seen, containsAll(['3', '4']));
      expect(place(), ('4', 3));
      expect(controller.atEnd.value, isTrue);
      expect(tester.takeException(), isNull);

      // Dropping one that is far behind changes nothing here.
      await show([three, four]);
      await settle();
      expect(place(), ('4', 3));
      expect(find.text('from 4 to null'), findsOneWidget);
    });
  }
}
