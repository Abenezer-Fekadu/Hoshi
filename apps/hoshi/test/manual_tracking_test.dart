import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/my_list.dart';
import 'package:hoshi/features/media/list_editor.dart';
import 'package:hoshi/features/media/quick_track.dart';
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
    Widget Function(ListItem item) child,
  ) async {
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
                final list = ref.watch(myListProvider(MediaType.manga)).value;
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
    expect(find.text('4 of 12 chapters'), findsOneWidget);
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
    expect(find.text('12'), findsOneWidget);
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
    expect(find.text('Your list is up to date'), findsOneWidget);
  });
}
