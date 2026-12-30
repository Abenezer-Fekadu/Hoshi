import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/title_extras.dart';
import 'package:hoshi/features/media/about_title.dart';
import 'package:hoshi/features/media/title_extras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

CatalogMedia _media(int id) => CatalogMedia(
  ids: MediaIds(anilist: id, mal: id),
  type: MediaType.anime,
  titles: MediaTitles(english: 'Season $id'),
);

void main() {
  testWidgets('parts of the page open, ask then, and stay open', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    final asked = <String>[];
    final details = CatalogDetails(
      media: _media(2),
      related: [
        RelatedMedia('Prequel', _media(1)),
        RelatedMedia('Sequel', _media(3)),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          secretStoreProvider.overrideWithValue(MemorySecrets()),
          trackersProvider.overrideWithValue([FakeTracker()]),
          seriesProvider.overrideWith((ref, id) {
            asked.add('series $id');
            return [
              for (var i = 1; i <= 3; i++)
                SeriesPart(
                  _media(i),
                  startsOn: PartialDate(year: 2020 + i),
                  isMain: i != 3,
                ),
            ];
          }),
          malTitleProvider.overrideWith((ref, title) {
            asked.add('page ${title.malId}');
            return (
              songs: (
                openings: const [ThemeSong('Lamp', artist: 'B', episodes: '4')],
                endings: const [ThemeSong('Row')],
              ),
              news: [TitleNews('First', link: Uri.https('x.com'))],
            );
          }),
          titleNewsProvider.overrideWith((ref, title) {
            asked.add('news ${title.malId}');
            return [
              for (final name in ['First', 'Second'])
                TitleNews(name, link: Uri.https('x.com')),
            ];
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SeasonButtons(details)),
                AboutTitle(details),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, ['page 2']);
    expect(find.text('Prequel'), findsWidgets);
    expect(find.text('Openings'), findsNothing);

    await tester.tap(find.text('Watch order'));
    await tester.tap(find.text('Openings and endings'));
    await tester.pumpAndSettle();
    expect(asked, ['page 2', 'series 2']);
    expect(find.text('You are here'), findsOneWidget);
    expect(find.textContaining('Side story · 2023'), findsOneWidget);
    expect(find.text('B · Episode 4'), findsOneWidget);
    expect(find.text('Endings'), findsOneWidget);

    await tester.tap(find.text('Openings and endings'));
    await tester.tap(find.text('Recent news'));
    await tester.pumpAndSettle();
    expect(find.text('Openings'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
    expect(asked.last, 'news 2');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(hours: 2));
    await database.close();
  });

  testWidgets('parts with nothing in them are not there', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    Future<void> show(FutureOr<TitlePage> Function() page) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          retry: (_, _) => null,
          overrides: [
            databaseProvider.overrideWithValue(database),
            malTitleProvider.overrideWith((_, _) => page()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SongsAndNews((type: MediaType.anime, malId: 2), 'Season 2'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    const none = <ThemeSong>[];
    await show(
      () => (songs: (openings: none, endings: none), news: const <TitleNews>[]),
    );
    expect(find.byType(Text), findsNothing);
    await show(() async => throw const TrackerException('No answer'));
    expect(find.byType(Text), findsNothing);
    await show(
      () => (
        songs: (openings: none, endings: const [ThemeSong('Row')]),
        news: const <TitleNews>[],
      ),
    );
    expect(find.text('Endings'), findsOneWidget);
    expect(find.text('Recent news'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(hours: 2));
    await database.close();
  });

  testWidgets('an order that could not be had says so and leads elsewhere', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    var asked = 0;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          seriesProvider.overrideWith((ref, id) async {
            if (asked++ == 0) throw const TrackerException('No answer.');
            return const [];
          }),
        ],
        child: MaterialApp(home: Scaffold(body: WatchOrder(_media(2)))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The order could not be loaded'), findsOneWidget);
    expect(find.text('No answer.'), findsOneWidget);
    expect(find.text('Open AniList'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('The order could not be loaded'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
