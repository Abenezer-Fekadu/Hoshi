import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/features/search/search_memory.dart';
import 'package:hoshi/features/search/search_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

typedef _Asked = ({String words, SearchFilters filters, List<int> without});

class _Catalogue implements Catalogue {
  final asked = <_Asked>[];

  @override
  Future<CatalogPage> search(
    String query,
    MediaType type,
    int page, {
    SearchFilters filters = const SearchFilters(),
    Iterable<int> without = const [],
  }) async {
    asked.add((words: query, filters: filters, without: [...without]));
    return CatalogPage([
      if (query != 'nothing')
        CatalogMedia(
          ids: const MediaIds(anilist: 7),
          type: type,
          titles: const MediaTitles(english: 'Clover'),
          format: 'TV',
          year: 2026,
          unitCount: 13,
        ),
    ], hasNextPage: false);
  }

  @override
  Future<List<TagInfo>> tags() async => const [
    (name: 'Isekai', group: 'Theme', description: 'Another world.'),
    (name: 'Pirates', group: 'Theme', description: 'At sea.'),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Catalogue catalogue;
  late ProviderContainer container;

  Future<void> open(
    WidgetTester tester, {
    SearchPage page = const SearchPage(),
    double textScale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    catalogue = _Catalogue();
    final database = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        catalogueProvider.overrideWithValue(catalogue),
        trackersProvider.overrideWithValue([
          FakeTracker()
            ..items = const [
              ListItem(
                CatalogMedia(
                  ids: MediaIds(anilist: 42),
                  type: MediaType.anime,
                  titles: MediaTitles(english: 'Mine'),
                ),
                ListEntry(id: 1, status: ListStatus.current),
              ),
            ],
        ]),
        secretStoreProvider.overrideWithValue(
          MemorySecrets()
            ..values['signIn.fake'] = '{"token":"t","id":1,"name":"Tester"}',
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      container.dispose();
      await database.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, Finder chip) async {
    await tester.scrollUntilVisible(
      chip,
      120,
      scrollable: find
          .descendant(
            of: find.byType(SingleChildScrollView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(chip);
    await tester.pump();
  }

  testWidgets('words and filters go together', (tester) async {
    await open(tester);
    expect(catalogue.asked, isEmpty);
    await tester.enterText(find.byType(TextField), 'clover');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(catalogue.asked.single.words, 'clover');
    expect(find.text('Clover'), findsOneWidget);

    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    // Once to have it, twice to be without it.
    await choose(tester, find.widgetWithText(FilterChip, 'Action'));
    await choose(tester, find.widgetWithText(FilterChip, 'Comedy'));
    await choose(tester, find.widgetWithText(FilterChip, 'Comedy'));
    await tester.tap(find.text('Show titles'));
    await tester.pumpAndSettle();
    expect(
      catalogue.asked.last.filters,
      const SearchFilters(genres: {'Action'}, withoutGenres: {'Comedy'}),
    );
    expect(find.text('Filters, 2'), findsOneWidget);

    // Each can be taken away where it is shown.
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(InputChip, 'Action'),
        matching: find.byTooltip('Remove filter'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      catalogue.asked.last.filters,
      const SearchFilters(withoutGenres: {'Comedy'}),
    );
    expect(catalogue.asked, hasLength(3));
  });

  testWidgets('every filter fits, also with large text', (tester) async {
    await open(
      tester,
      page: const SearchPage(showFilters: true),
      textScale: 1.5,
    );
    await choose(tester, find.text('Hide what is on my list'));
    await tester.enterText(find.byType(TextField).last, 'pir');
    await tester.pump();
    await choose(tester, find.widgetWithText(FilterChip, 'Pirates'));
    await choose(tester, find.widgetWithText(ChoiceChip, 'Up to 13'));
    await choose(tester, find.widgetWithText(FilterChip, 'Light novel'));
    await tester.tap(find.text('Show titles'));
    await tester.pumpAndSettle();
    expect(catalogue.asked.last.without, [42]);
    expect(
      catalogue.asked.last.filters,
      const SearchFilters(
        tags: {'Pirates'},
        maxUnits: 13,
        origins: {MediaOrigin.lightNovel},
      ),
    );
  });

  testWidgets('searches are remembered and can be kept', (tester) async {
    await open(tester, page: const SearchPage(genre: 'Drama'));
    expect(catalogue.asked.single.filters.genres, {'Drama'});
    await tester.tap(find.byTooltip('Keep this search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'clo');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'clover');
    await tester.pumpAndSettle(const Duration(seconds: 1));

    List<String> names(TextSetting setting) => [
      for (final search in readSearches(
        container.read(preferencesProvider).get(setting),
      ))
        search.name,
    ];
    expect(names(Settings.savedSearches), ['Drama']);
    // Not the half word on the way there.
    expect(names(Settings.recentSearches), ['"clover", Drama', 'Drama']);
  });

  testWidgets('says what to do when nothing is found', (tester) async {
    await open(tester, page: const SearchPage(genre: 'Drama'));
    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.text('Remove all filters'));
    await tester.pumpAndSettle();
    expect(catalogue.asked.last.filters.count, 0);
    expect(find.text('Check the spelling or try fewer words.'), findsOneWidget);
    // What finds nothing is not worth remembering.
    expect(
      container.read(preferencesProvider).get(Settings.recentSearches),
      isNot(contains('nothing')),
    );
  });
}
