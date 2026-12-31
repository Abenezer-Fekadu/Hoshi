import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/browse/browse_page.dart';
import 'package:hoshi/features/browse/everywhere.dart';
import 'package:hoshi/features/browse/everywhere_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

/// Two pages of anime. Page two fails until [healthy] is set.
class FakeSource implements MediaSource {
  FakeSource(this.name);

  final String name;
  bool healthy = true;
  List<SourceFilter> offered = const [];
  FilterChoices? asked;
  int searches = 0;

  /// How many searches run now, in all sources, and the most there were.
  static int running = 0;
  static int most = 0;

  @override
  Future<MediaPage> browse(
    SourceListing listing,
    MediaType type,
    int page,
  ) async {
    if (page == 2 && !healthy) throw const SourceException('Site is down');
    return MediaPage(
      entries: [
        MediaEntry(id: '$page', type: type, title: '$name title $page'),
      ],
      hasNextPage: page == 1,
    );
  }

  @override
  Future<List<SourceFilter>> filters(MediaType type) async => offered;

  @override
  Future<TitleAddress?> locate(Uri link) async =>
      link.path == '/a/1' ? (id: '1', type: MediaType.anime) : null;

  @override
  Future<MediaPage> search(
    String query,
    MediaType type,
    int page, {
    FilterChoices filters = const FilterChoices.none(),
  }) async {
    asked = filters;
    searches++;
    if (++running > most) most = running;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    running--;
    if (query == 'broken') throw SourceException('$name is down');
    return MediaPage(
      entries: [
        if (query == 'owl' && name.endsWith('7'))
          MediaEntry(id: 'o', type: type, title: 'Owl of $name'),
        if (filters['genre'].contains('drama'))
          MediaEntry(id: 'd', type: type, title: 'A drama'),
      ],
      hasNextPage: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

InstalledExtension extension(String id) => InstalledExtension(
  Extension(
    id: id,
    manifest:
        '{"id":"$id","name":"$id","version":1,"apiVersion":1,'
        '"language":"en","types":["anime"],"hosts":[]}',
    script: '',
    repositoryUrl: '',
    settings: '{}',
    enabled: true,
  ),
);

Future<void> open(
  WidgetTester tester,
  Map<String, FakeSource> sources, {
  AppPreferences preferences = const AppPreferences(),
}) async {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialPreferencesProvider.overrideWithValue(preferences),
        installedExtensionsProvider.overrideWith(
          (ref) => Stream.value(sources.keys.map(extension).toList()),
        ),
        sourceProvider.overrideWith((ref, id) async => sources[id]!),
      ],
      child: const MaterialApp(home: Scaffold(body: BrowsePage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hidden extensions are only searched when asked for', (
    tester,
  ) async {
    final sources = {
      for (final id in ['a7', 'b7', 'c7']) id: FakeSource(id),
    };
    await open(
      tester,
      sources,
      preferences: const AppPreferences()
          .having(Settings.hiddenExtensions, 'c7')
          .having(Settings.directExtensions, 'b7'),
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), 'owl');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Found in 2 of 2 extensions'), findsOneWidget);
    expect(sources['c7']!.searches, 0);

    // Without those that title pages leave out.
    await tap('Used on title pages 1');
    expect(find.text('Found in 1 of 1 extensions'), findsOneWidget);
    expect(find.text('Owl of a7'), findsOneWidget);

    await tap('Hidden 1');
    expect(find.text('Owl of c7'), findsOneWidget);
    expect(sources['c7']!.searches, 1);
    await tap('All 2');
    expect(find.text('Found in 2 of 2 extensions'), findsOneWidget);
  });

  testWidgets('without extensions it says how to get one', (tester) async {
    await open(tester, {});
    expect(find.text('Get extensions'), findsOneWidget);
  });

  testWidgets('loads further pages, and can retry one that failed', (
    tester,
  ) async {
    final source = FakeSource('solo')..healthy = false;
    await open(tester, {'solo': source});
    expect(find.text('solo title 1'), findsOneWidget);
    expect(find.text('Site is down'), findsOneWidget);
    source.healthy = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('solo title 1'), findsOneWidget);
    expect(find.text('solo title 2'), findsOneWidget);
  });

  testWidgets('several sources are shown together, then one by one', (
    tester,
  ) async {
    await open(tester, {'one': FakeSource('one'), 'two': FakeSource('two')});
    expect(find.text('one title 1'), findsOneWidget);
    expect(find.text('two title 1'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'two'));
    await tester.pumpAndSettle();
    expect(find.text('one title 1'), findsNothing);
    expect(find.text('two title 2'), findsOneWidget);
  });

  testWidgets('a source can be narrowed down by its own filters', (
    tester,
  ) async {
    final source = FakeSource('solo')
      ..offered = [
        SourceFilter(
          key: 'genre',
          title: 'Genres',
          kind: FilterKind.many,
          canExclude: true,
          options: [
            for (final name in ['drama', 'comedy']) FilterOption(name, name),
          ],
        ),
      ];
    await open(tester, {'solo': source});
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('drama'));
    await tester.pump();
    // Once for with, twice for without.
    await tester.tap(find.text('comedy'));
    await tester.pump();
    await tester.tap(find.text('comedy'));
    await tester.pump();
    await tester.tap(find.text('Show titles'));
    await tester.pumpAndSettle();
    expect(source.asked?.values, {
      'genre': ['drama'],
      'not:genre': ['comedy'],
    });
    expect(find.text('A drama'), findsOneWidget);
    expect(find.text('Popular'), findsNothing);

    await tester.tap(find.byTooltip('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('solo title 1'), findsOneWidget);
  });

  testWidgets('going back takes one step at a time', (tester) async {
    tester.view
      ..physicalSize = const Size(500, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, {'one': FakeSource('one'), 'two': FakeSource('two')});
    Future<bool> back() async {
      final stayed = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      return stayed;
    }

    // Opened from the titles of all, and looked for something there.
    await tester.tap(find.text('Show all').last);
    await tester.pumpAndSettle();
    expect(find.text('one title 1'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No results for “zzz”'), findsOneWidget);

    expect(await back(), isTrue);
    expect(find.text('two title 1'), findsOneWidget);
    expect(find.text('one title 1'), findsNothing);
    expect(await back(), isTrue);
    expect(find.text('one title 1'), findsOneWidget);
    expect(find.text('two title 1'), findsOneWidget);
    // Nothing is left to undo, so the page itself goes.
    expect(await back(), isFalse);
  });

  testWidgets('a search in all of them can be narrowed down', (tester) async {
    tester.view
      ..physicalSize = const Size(900, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sources = {
      for (final id in ['s1', 's7', 's17']) id: FakeSource(id),
    };
    await open(tester, sources);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BrowsePage)),
    );
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.pinnedExtensions, 's17,s1');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'owl');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Found in 2 of 3 extensions'), findsOneWidget);

    await tester.tap(find.text('Pinned 2'));
    await tester.pumpAndSettle();
    expect(find.text('Found in 1 of 2 extensions'), findsOneWidget);
    expect(sources['s7']!.searches, 1);
    expect(find.text('Nothing found'), findsNothing);

    await tester.tap(find.text('Has results'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
  });

  test('a close match has all of the words', () {
    expect(isClose('night OWL', 'The Owl of the Night!'), isTrue);
    expect(isClose('one-punch', 'One Punch Man'), isTrue);
    expect(isClose('night owl', 'Night Train'), isFalse);
    expect(isClose('ナイト', 'ナイト・トレイン'), isTrue);
  });

  testWidgets('without filters there is no button for them', (tester) async {
    await open(tester, {'solo': FakeSource('solo')});
    expect(find.text('Filters'), findsNothing);
  });

  testWidgets('a search with no matches says so', (tester) async {
    await open(tester, {'solo': FakeSource('solo')});
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No results for “zzz”'), findsOneWidget);
  });

  testWidgets('searches many extensions a few at a time', (tester) async {
    final sources = {for (var i = 0; i < 60; i++) 's$i': FakeSource('s$i')};
    await open(tester, sources);
    Future<void> find_(String words) async {
      await tester.enterText(find.byType(TextField), words);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    FakeSource.most = 0;
    await find_('owl');
    expect(find.text('Found in 6 of 60 extensions'), findsOneWidget);
    expect(find.text('Owl of s7'), findsOneWidget);
    expect(FakeSource.most, 4);
    // Scrolling there and back asks nobody again.
    await tester.scrollUntilVisible(
      find.textContaining('and 46 more.'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(EverywhereView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('and 46 more.'), findsOneWidget);
    expect(sources.values.every((s) => s.searches == 1), isTrue);

    await find_('broken');
    expect(find.text('55 more did not answer.'), findsOneWidget);
  });
}
