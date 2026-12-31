import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/downloads.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/episode_facts.dart';
import 'package:hoshi/core/sources/episode_notes.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/favourites.dart';
import 'package:hoshi/core/tracking/links.dart';
import 'package:hoshi/features/details/unit_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart' show EpisodeStill, NextEpisode;

const TitleKey _key = (sourceId: 's', entryId: 'a', type: MediaType.manga);

class _Library implements LibraryRepository {
  final log = <String>[];

  @override
  Future<void> setBookmark(
    TitleKey key,
    MediaEntry entry,
    String unitId,
    bool on,
  ) async => log.add('bookmark $unitId $on');

  @override
  Future<void> saveProgress({
    required TitleKey key,
    required MediaEntry entry,
    required MediaUnit unit,
    required int position,
    required int total,
    required bool completed,
    bool asked = false,
  }) async => log.add('finished ${unit.id}');

  @override
  Future<void> finishAll(
    TitleKey key,
    MediaEntry entry,
    List<MediaUnit> units,
  ) async => log.add('all ${units.length}');

  @override
  Future<void> clearUnitProgress(TitleKey key, Iterable<String> ids) async =>
      log.add('cleared ${ids.toSet().join(' ')}');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Library library;

  Future<void> open(
    WidgetTester tester, {
    AppPreferences preferences = const AppPreferences(),
    NextEpisode? next,
    int onList = 0,
  }) async {
    library = _Library();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favouritesProvider.overrideWith((ref) => Stream.value(const [])),
          databaseProvider.overrideWithValue(database),
          libraryRepositoryProvider.overrideWithValue(library),
          initialPreferencesProvider.overrideWithValue(preferences),
          progressProvider.overrideWith((_, _) => Stream.value(const {})),
          titleDownloadsProvider.overrideWith((_, _) => Stream.value(const {})),
          episodeKindsProvider.overrideWith(
            (_, _) async => const EpisodeKinds(filler: {2}),
          ),
          bookmarksProvider.overrideWith((_, _) => Stream.value(const {'2'})),
          linkProvider.overrideWith(
            (_, _) => Stream.value(
              onList == 0
                  ? null
                  : TitleLink(
                      sourceId: 's',
                      entryId: 'a',
                      type: MediaType.manga,
                      anilistId: 7,
                      chosenAt: DateTime(2026),
                    ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.3,
            child: child!,
          ),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                UnitList(
                  _key,
                  MediaDetails(
                    entry: const MediaEntry(
                      id: 'a',
                      type: MediaType.manga,
                      title: 'A',
                    ),
                    units: [
                      for (final n in [1, 2, 5])
                        MediaUnit(
                          id: '$n',
                          title: 'Chapter $n',
                          number: n.toDouble(),
                        ),
                    ],
                  ),
                  next: next,
                  tracked: (units: onList, volumes: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sliding bookmarks and finishes', (tester) async {
    await open(tester);
    final card = find.text('Chapter 1', findRichText: true);
    await tester.drag(card, const Offset(200, 0));
    await tester.pumpAndSettle();
    await tester.drag(card, const Offset(-200, 0));
    await tester.pumpAndSettle();
    // A short push is a mistake.
    await tester.drag(card, const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(library.log, ['bookmark 1 true', 'finished 1']);
    expect(card, findsOneWidget);

    await tester.drag(
      find.textContaining('Chapter 2', findRichText: true),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();
    expect(library.log.last, 'bookmark 2 false');
  });

  testWidgets('asks before a list goes back over several', (tester) async {
    await open(tester, onList: 2);
    Future<void> slide(String chapter) async {
      await tester.drag(
        find.textContaining(chapter, findRichText: true),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();
    }

    await slide('Chapter 1');
    expect(find.text('Start over?'), findsOneWidget);
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(library.log, ['cleared 1 2 5']);

    // The last one needs no question.
    await slide('Chapter 2');
    expect(find.text('Go back'), findsNothing);
    expect(library.log.last, 'cleared 2');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('sliding does what the person chose', (tester) async {
    await open(
      tester,
      preferences: const AppPreferences()
          .having(Settings.swipeRight, UnitSwipe.nothing)
          .having(Settings.swipeLeft, UnitSwipe.bookmark),
    );
    final card = find.text('Chapter 1', findRichText: true);
    await tester.drag(card, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(library.log, isEmpty);
    await tester.drag(card, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(library.log, ['bookmark 1 true']);
  });

  testWidgets('holding shows everything else', (tester) async {
    await open(tester);
    await tester.longPress(find.text('Chapter 5', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Download'), findsOneWidget);
    await tester.tap(find.text('Mark all before it as finished'));
    await tester.pumpAndSettle();
    expect(library.log, ['all 2']);
  });

  testWidgets('a filter for all titles never hides a whole one', (
    tester,
  ) async {
    await open(
      tester,
      preferences: const AppPreferences().having(
        Settings.unitView(MediaType.manga),
        '{"downloaded":"only"}',
      ),
    );
    expect(find.text('Chapter 1', findRichText: true), findsOneWidget);
    expect(find.textContaining('“downloaded”'), findsOneWidget);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('Use for all manga'), findsOneWidget);
  });

  testWidgets('shows gaps, filters and what comes next', (tester) async {
    await open(
      tester,
      next: NextEpisode(6, DateTime.now().add(const Duration(hours: 30))),
    );
    expect(find.text('Chapters 3 to 4 are missing'), findsOneWidget);
    expect(find.text('Episode 6 comes in 1 day'), findsOneWidget);

    Future<void> tap(Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Filter, sort and display'));
    await tap(find.text('Only').at(1));
    await tap(find.byTooltip('Close'));
    expect(find.text('Chapter 1', findRichText: true), findsNothing);
    expect(find.textContaining('missing'), findsNothing);
    expect(find.text('Showing 1 of 3 chapters: bookmarked'), findsOneWidget);

    await tap(find.byTooltip('Filter, sort and display'));
    await tap(find.text('Only').at(2));
    await tap(find.byTooltip('Close'));
    expect(find.text('3 chapters are hidden'), findsOneWidget);
    expect(find.textContaining('“bookmarked, downloaded”'), findsOneWidget);
    await tap(find.text('Show all chapters'));
    expect(find.text('Chapter 1', findRichText: true), findsOneWidget);

    for (final layout in ['Compact', 'Numbers']) {
      await tap(find.byTooltip('Filter, sort and display'));
      await tap(find.text('Display'));
      await tap(find.text(layout));
      await tap(find.byTooltip('Close'));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('shows episodes with a picture and what happens', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 900);
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const TitleKey key = (sourceId: 's', entryId: 'b', type: MediaType.anime);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favouritesProvider.overrideWith((ref) => Stream.value(const [])),
          databaseProvider.overrideWithValue(database),
          initialPreferencesProvider.overrideWithValue(const AppPreferences()),
          progressProvider.overrideWith((_, _) => Stream.value(const {})),
          linkProvider.overrideWith((_, _) => Stream.value(null)),
          titleDownloadsProvider.overrideWith((_, _) => Stream.value(const {})),
          bookmarksProvider.overrideWith((_, _) => Stream.value(const {})),
          episodeKindsProvider.overrideWith((_, _) async => EpisodeKinds.none),
          episodeNotesProvider.overrideWith(
            (_, _) async => EpisodeNotes.merge((
              minutes: 24,
              episodes: const [EpisodeStill(1, title: 'Low tide')],
            ), null),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          home: const Scaffold(
            body: CustomScrollView(
              slivers: [
                UnitList(
                  key,
                  MediaDetails(
                    entry: MediaEntry(
                      id: 'b',
                      type: MediaType.anime,
                      title: 'B',
                    ),
                    units: [
                      MediaUnit(
                        id: '1',
                        title: 'Episode 1',
                        number: 1,
                        description: 'The islands have moved again.',
                      ),
                      MediaUnit(id: '2', title: 'Episode 2', number: 2),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('1. Low tide', findRichText: true), findsOneWidget);
    expect(find.text('The islands have moved again.'), findsOneWidget);
    expect(find.text('24 min'), findsNWidgets(2));
    expect(find.text('Episode 2', findRichText: true), findsOneWidget);
  });
}
