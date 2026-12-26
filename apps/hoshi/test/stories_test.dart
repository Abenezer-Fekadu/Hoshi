import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/net/offline.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/tracking/stories.dart';
import 'package:hoshi/core/widgets/message_view.dart';
import 'package:hoshi/features/profile/story_viewer.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

Story _story(int id, int by) => Story(
  id: id,
  by: Account(id: by, name: 'P$by'),
  at: DateTime(2026, 1, 1, id),
  text: 'Story $id',
);

void main() {
  test('stories are grouped, with what is new first', () {
    final stories = [for (final (id, by) in _all) _story(id, by)];
    final reels = reelsOf(stories, const {2: 9, 3: 5}, me: 1);
    expect([for (final reel in reels) reel.by.id], [3, 4, 2]);
    expect([for (final story in reels.first.stories) story.id], [5, 8]);
    expect(reels.first.startAfter(5), 1);
    // From the beginning again, once all was seen.
    expect(reels.last.startAfter(9), 0);
    expect(readSeen('{"3":5}'), {3: 5});
    expect(readSeen('what'), isEmpty);
  });

  test('says how long ago something was', () {
    final now = DateTime(2026, 5, 2, 12);
    String ago(Duration passed) => timeAgo(now.subtract(passed), now: now);
    expect(ago(const Duration(seconds: 20)), 'just now');
    expect(ago(const Duration(minutes: 1)), '1 minute ago');
    expect(ago(const Duration(hours: 5)), '5 hours ago');
    expect(ago(const Duration(days: 3)), '3 days ago');
  });

  testWidgets('go on by themselves and close after the last', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storiesProvider.overrideWith((_) async => null)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showStories(context, [
                Reel(const Account(id: 2, name: 'P2'), [
                  _story(1, 2),
                  _story(2, 2),
                ]),
                Reel(const Account(id: 3, name: 'P3'), [_story(3, 3)]),
              ], 0),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Story 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Story 2'), findsOneWidget);
    await tester.tap(find.text('Story 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Story 3'), findsOneWidget);
    await tester.tap(find.text('Story 3'));
    await tester.pumpAndSettle();
    expect(find.text('Story 3'), findsNothing);
  });

  test('nothing is sent while offline', () async {
    var sent = 0;
    final client = OfflineGuard(
      MockClient((_) async {
        sent++;
        return http.Response('{}', 200);
      }),
    );
    final container = ProviderContainer(
      overrides: [
        initialPreferencesProvider.overrideWithValue(
          const AppPreferences().having(Settings.offline, true),
        ),
      ],
    );
    addTearDown(() {
      container.dispose();
      OfflineGuard.isUp = false;
    });
    expect(container.read(offlineProvider), Offline.chosen);
    final anilist = AniList(client);
    Object? error;
    try {
      await anilist.search('x', MediaType.anime, 1);
    } on TrackerException catch (e) {
      error = e;
    }
    expect(errorMessage(error!), offlineMessage);
    expect(sent, 0);
  });
}

const _all = [(9, 2), (8, 3), (7, 1), (6, 4), (5, 3)];
