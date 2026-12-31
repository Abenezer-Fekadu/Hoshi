import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/favourites.dart';
import 'package:hoshi/core/tracking/my_list.dart';
import 'package:hoshi/features/media/list_editor.dart';
import 'package:hoshi/features/media/quick_track.dart';
import 'package:hoshi/features/media/rate_finished.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

/// No extension and no source anywhere: only the list.
void main() {
  const media = CatalogMedia(
    ids: MediaIds(anilist: 7),
    type: MediaType.manga,
    titles: MediaTitles(english: 'Moth Hour'),
    unitCount: 12,
    volumeCount: 3,
  );
  late FakeTracker tracker;

  Future<void> open(
    WidgetTester tester,
    ListEntry entry,
    Widget Function(ListItem item) child, {
    CatalogMedia media = media,
  }) async {
    tracker = FakeTracker()
      ..items = [ListItem(media, entry)]
      ..progress[7] = entry.progress;
    tester.view
      ..physicalSize = const Size(420, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favouritesProvider.overrideWith((ref) => Stream.value(const [])),
          trackersProvider.overrideWithValue([tracker]),
          secretStoreProvider.overrideWithValue(
            MemorySecrets()
              ..values['signIn.fake'] = '{"token":"t","id":1,"name":"Tester"}',
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) {
                final list = ref.watch(myListProvider(media.type)).value;
                return list == null || list.isEmpty
                    ? const SizedBox()
                    : child(list.first);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('one tap counts a chapter, and can be undone', (tester) async {
    await open(
      tester,
      const ListEntry(id: 1, status: ListStatus.current, progress: 4),
      (item) => TrackCard(item, title: 'Moth Hour'),
    );
    expect(find.bySemanticsLabel(RegExp('4 read, 12 in all')), findsOneWidget);
    await tester.tap(find.text('Mark chapter 5 as read'));
    await tester.pumpAndSettle();
    expect(tracker.progress[7], 5);
    expect(find.text('Chapter 5 marked as read'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(tracker.progress[7], 4);
  });

  testWidgets('a poster names the chapter it ticks off', (tester) async {
    await open(
      tester,
      const ListEntry(id: 1, status: ListStatus.current, progress: 4),
      (item) => Center(child: CountUpButton(item)),
    );
    expect(find.bySemanticsLabel('Mark chapter 5 as read'), findsWidgets);
    await tester.tap(find.text('Ch. 5'));
    await tester.pump(const Duration(milliseconds: 100));
    // Ticked for a moment, before the next one is offered.
    expect(find.text('Ch. 5'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Ch. 6'), findsOneWidget);
    expect(tracker.progress[7], 5);
  });

  testWidgets('the end of a title takes a score and completes it', (
    tester,
  ) async {
    await open(
      tester,
      const ListEntry(id: 1, status: ListStatus.current, progress: 12),
      (_) => Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () =>
              showRateFinished(context, ref, (type: media.type, id: 7)),
          child: const Text('End'),
        ),
      ),
    );
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    expect(find.text('No score'), findsOneWidget);
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    expect(find.text('5.0'), findsWidgets);
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(tracker.lastChange?.score, 50);
    expect(tracker.lastChange?.status, ListStatus.completed);
    expect(find.text('Moved to completed'), findsOneWidget);
  });

  testWidgets('every field can be changed by hand', (tester) async {
    await open(
      tester,
      const ListEntry(id: 1, status: ListStatus.current, progress: 4),
      (_) => Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () => editListEntry(context, ref, media, 'Moth Hour'),
          child: const Text('Edit'),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '99');
    await tester.pump();
    // There are only 12, and with those it is complete.
    expect(find.widgetWithText(TextField, '12'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Notes'),
      'Lovely ending',
    );
    await tester.scrollUntilVisible(
      find.text('Private'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Private'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final change = tracker.lastChange!;
    expect(change.status, ListStatus.completed);
    expect((change.progress, change.volumes), (12, 3));
    expect(change.finishedOn?.date, isNotNull);
    expect((change.notes, change.isPrivate), ('Lovely ending', true));
    // What was not touched is not sent.
    expect((change.score, change.repeats), (null, null));
    // It is no longer where it was, so say where it went.
    expect(find.text('Moved to Completed'), findsOneWidget);
  });

  group('while only 12 of 13 are out', () {
    final airing = CatalogMedia(
      ids: const MediaIds(anilist: 7),
      type: MediaType.anime,
      titles: const MediaTitles(english: 'Clover'),
      status: AiringStatus.releasing,
      unitCount: 13,
      next: NextEpisode(13, DateTime.now().add(const Duration(days: 2))),
    );

    Future<void> edit(WidgetTester tester, ListEntry entry) async {
      await open(
        tester,
        entry,
        media: airing,
        (_) => Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => editListEntry(context, ref, airing, 'Clover'),
            child: const Text('Edit'),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
    }

    testWidgets('the last one cannot be set', (tester) async {
      await edit(
        tester,
        const ListEntry(id: 1, status: ListStatus.current, progress: 9),
      );
      expect(find.text('Out so far'), findsOneWidget);
      expect(find.textContaining('Episode 13 comes in'), findsOneWidget);
      await tester.tap(find.text('Completed'));
      await tester.enterText(find.byType(TextField).first, '13');
      await tester.pump();
      expect(find.widgetWithText(TextField, '12'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(tracker.lastChange!.progress, 12);
      // Still among those being watched.
      expect(tracker.lastChange!.status, isNull);
      expect(find.text('Your list is up to date'), findsOneWidget);
    });

    testWidgets('one that was completed too early goes back', (tester) async {
      await edit(
        tester,
        ListEntry(
          id: 1,
          status: ListStatus.completed,
          progress: 13,
          finishedOn: DateTime(2026, 12, 20),
        ),
      );
      expect(find.textContaining('Only 12 episodes are out'), findsOneWidget);
      await tester.tap(find.text('Watching'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final change = tracker.lastChange!;
      expect((change.status, change.progress), (ListStatus.current, 12));
      expect(change.finishedOn, (date: null));
      expect(find.text('Moved to Watching'), findsOneWidget);
    });

    testWidgets('its page offers the same', (tester) async {
      await open(
        tester,
        const ListEntry(id: 1, status: ListStatus.completed, progress: 13),
        media: airing,
        (item) => TrackCard(item, title: 'Clover'),
      );
      await tester.tap(find.textContaining('Set it to 12'));
      await tester.pumpAndSettle();
      expect(tracker.lastChange!.progress, 12);
      expect(tracker.lastChange!.status, ListStatus.current);
      expect(find.textContaining('Set it to 12'), findsNothing);
      // Nothing more to tick off until the next one is out.
      expect(find.textContaining('Mark episode'), findsNothing);
    });
  });
}
