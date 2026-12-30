import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/features/reader/paged_view.dart';
import 'package:hoshi/features/reader/reader_bars.dart';
import 'package:hoshi/features/reader/reader_controller.dart';
import 'package:hoshi/features/reader/reader_look.dart';
import 'package:hoshi/features/reader/side_slider.dart';
import 'package:hoshi/features/reader/strip_view.dart';
import 'package:hoshi/features/settings/pages/reader_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaUnit;

import 'support/chapters.dart';

void main() {
  void phone(WidgetTester tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
  }

  for (final direction in [ReaderDirection.down, ReaderDirection.up]) {
    testWidgets('two fingers zoom a strip that goes ${direction.name}', (
      tester,
    ) async {
      phone(tester);
      final chapter = chapterOf(1, 6);
      final controller = ReaderController(chapter: chapter, page: 2);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: StripView(
            controller: controller,
            chapters: [chapter],
            direction: direction,
            join: (_) => const Text('The end'),
          ),
        ),
      );
      Future<void> wait([int frames = 30]) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await wait();
      ScrollPosition position() =>
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      Offset page() =>
          tester.getCenter(find.byKey(ValueKey<Object>((chapter.id, 2))));

      // Which part of the strip is at a point of the screen.
      Future<void> pinch(Offset middle, double from, double to) async {
        final a = await tester.startGesture(middle - Offset(0, from / 2));
        final b = await tester.startGesture(middle + Offset(0, from / 2));
        await wait(1);
        for (var i = 1; i <= 10; i++) {
          final half = (from + (to - from) * i / 10) / 2;
          await a.moveTo(middle - Offset(0, half));
          await b.moveTo(middle + Offset(0, half));
          await wait(1);
        }
        await a.up();
        await b.up();
        await wait();
      }

      const middle = Offset(300, 350);
      final before = page();
      await pinch(middle, 100, 200);
      expect(controller.zoom.value, closeTo(2, .01));
      expect(position().viewportDimension, closeTo(400, 1));
      // What was between the fingers is still there.
      final after = page();
      expect(after.dy - middle.dy, closeTo((before.dy - middle.dy) * 2, 1));
      expect(after.dx - middle.dx, closeTo((before.dx - middle.dx) * 2, 1));
      expect(controller.pinched, isTrue);

      // One finger scrolls as far as it goes, and moves to the side too.
      final down = page();
      final finger = await tester.startGesture(const Offset(200, 400));
      await finger.moveBy(const Offset(0, 30));
      await finger.moveBy(const Offset(20, 0));
      await wait(1);
      final start = page();
      expect(start, isNot(down));
      await finger.moveBy(const Offset(15, 50));
      await wait(1);
      expect((page() - start).dy, closeTo(50, 1));
      expect((page() - start).dx, closeTo(15, 1));
      await finger.up();
      await wait(60);

      // To its very ends.
      position().jumpTo(0);
      await wait(5);
      final first = tester.getRect(
        find.byKey(ValueKey<Object>((chapter.id, 0))),
      );
      expect(
        direction == ReaderDirection.down ? first.top : first.bottom,
        closeTo(direction == ReaderDirection.down ? 0 : 800, 1),
      );

      // Smaller than the screen, with more of it in view and in the middle.
      controller.onZoom!(middle);
      await wait();
      expect(controller.zoom.value, 1);
      await pinch(middle, 300, 60);
      expect(controller.zoom.value, .5);
      expect(position().viewportDimension, closeTo(1600, 1));
      expect(
        tester.getCenter(find.byKey(ValueKey<Object>((chapter.id, 0)))).dx,
        closeTo(200, 1),
      );
      // It scrolls at the sides too.
      position().jumpTo(200);
      await wait(2);
      await tester.dragFrom(
        const Offset(10, 400),
        Offset(0, direction == ReaderDirection.down ? 100 : -100),
      );
      await wait();
      expect(position().pixels, lessThan(150));
      controller.onZoomTo!(1);
      await wait();
      expect(controller.zoom.value, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a page grows around the finger, not past its edges', (
    tester,
  ) async {
    phone(tester);
    final chapter = chapterOf(1, 3);
    final controller = ReaderController(chapter: chapter, page: 0);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PagedView(
          controller: controller,
          chapters: [chapter],
          direction: ReaderDirection.leftToRight,
          join: (_) => const SizedBox(),
        ),
      ),
    );
    await tester.pump();
    controller.onZoom!(const Offset(400, 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.zoom.value, inExclusiveRange(1, 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.zoom.value, closeTo(2, .001));
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer).first,
    );
    final at = viewer.transformationController!.value.getTranslation();
    expect((at.x, at.y), (-400, -800));
    controller.step(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect((controller.page, controller.zoom.value), (1, 1));
  });

  Future<void> show(WidgetTester tester, Widget child) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPreferencesProvider.overrideWithValue(const AppPreferences()),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
  }

  for (final left in [true, false]) {
    testWidgets('the slider at the side is slim, '
        '${left ? 'left' : 'right'}', (tester) async {
      phone(tester);
      final controller = ReaderController(chapter: chapterOf(1, 19), page: 7);
      addTearDown(controller.dispose);
      await show(
        tester,
        SideSlider(controller, visible: true, left: left, upwards: false),
      );
      final panel = tester.getRect(
        find
            .ancestor(of: find.byType(Slider), matching: find.byType(SizedBox))
            .last,
      );
      expect(panel.width, 46);
      expect(panel.height, inInclusiveRange(300, 400));
      expect(left ? panel.left : 400 - panel.right, closeTo(12, 1));
      expect(find.text('8'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      var to = -1;
      controller.onJump = (page) => to = page;
      await tester.tapAt(Offset(panel.center.dx, panel.bottom - 50));
      expect(to, greaterThan(14));
    });
  }

  testWidgets('every part of the settings fits a small phone', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await show(
      tester,
      ReaderSheet(title: chapterOf(1, 1).open.key, webtoon: true),
    );
    for (final part in ReaderPart.values) {
      await tester.tap(find.text(part.label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: part.label);
    }
    expect(find.text('Sepia'), findsOneWidget);
  });

  for (final width in [320.0, 412.0, 900.0]) {
    testWidgets('the controls fit a screen of $width', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(width, 640);
      addTearDown(tester.view.reset);
      final controller = ReaderController(chapter: chapterOf(3, 9), page: 2);
      addTearDown(controller.dispose);
      MediaUnit? opened;
      final done = <String>[];
      await show(
        tester,
        ReaderBars(
          visible: true,
          open: controller.chapter.open,
          controller: controller,
          look: ReaderLook.webtoon,
          webtoon: false,
          withSlider: true,
          onOpen: (unit) => opened = unit,
          onAuto: () => done.add('auto'),
          onSavePage: () => done.add('save'),
          onSharePage: () => done.add('share'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Nobody knows where it is on the web.
      expect(find.byIcon(Icons.language_rounded), findsNothing);
      await tester.tap(find.text('Auto scroll'));
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Share the link'), findsNothing);
      await tester.tap(find.text('Save this page'));
      await tester.pumpAndSettle();
      expect(done, ['auto', 'save']);

      await tester.tap(find.text('Long strip'));
      await tester.pumpAndSettle();
      expect(find.text('Direction'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chapters'));
      await tester.pumpAndSettle();
      expect(find.text('You are reading this'), findsOneWidget);
      await tester.tap(find.text('Chapter 4'));
      await tester.pumpAndSettle();
      expect(opened?.id, '4');
      expect(find.text('You are reading this'), findsNothing);
      expect(tester.takeException(), isNull);
      // Lets go of the library, so that it can be closed.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
