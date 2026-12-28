import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/next_chapter.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/details/unit_outline.dart';
import 'package:hoshi/features/details/unit_view.dart';
import 'package:source_api/source_api.dart';

List<MediaUnit> _units(List<double?> numbers) => [
  for (final (i, number) in numbers.indexed)
    MediaUnit(id: '$i', title: 'Unit $i', number: number),
];

List<String> _missing(MediaType type, List<double?> numbers) => [
  for (final row in withMissing(type, _units(numbers)))
    if (row is MissingUnits) row.label(type),
];

MediaDetails _published(List<DateTime> dates, {PublishStatus? status}) =>
    MediaDetails(
      entry: const MediaEntry(id: 'a', type: MediaType.manga, title: 'A'),
      status: status ?? PublishStatus.ongoing,
      units: [
        for (final (i, date) in dates.indexed)
          MediaUnit(id: '$i', title: '$i', publishedAt: date),
      ],
    );

void main() {
  test('names what a site skips', () {
    expect(_missing(MediaType.manga, [1, 2, 4, 5, 9]), [
      'Chapter 3 is missing',
      'Chapters 6 to 8 are missing',
    ]);
    expect(_missing(MediaType.manga, [3, 4]), ['Chapters 1 to 2 are missing']);
    expect(_missing(MediaType.anime, [13, 14, 16]), ['Episode 15 is missing']);
  });

  test('halves, versions, extras and new volumes are no gap', () {
    expect(_missing(MediaType.manga, [0, 1, 1, 1.5, 2, null, 3, 3.5, 4]), []);
    expect(_missing(MediaType.manga, [1, 2, 3, 1, 2]), []);
    expect(_missing(MediaType.manga, [10.5]), ['Chapters 1 to 10 are missing']);
    expect(_missing(MediaType.manga, [.5, 1]), []);
  });

  test('filters by everything that is chosen', () {
    final units = _units([1, 2, 3, 4]);
    final progress = {
      '1': UnitProgress(
        sourceId: 's',
        entryId: 'a',
        unitId: '1',
        unitTitle: '',
        position: 1,
        total: 1,
        completed: true,
        updatedAt: DateTime(2026),
      ),
    };
    List<String> ids(UnitView view) => [
      for (final unit in arrangeUnits(
        units,
        view,
        progress: progress,
        bookmarks: {'1', '2'},
        downloads: const {},
        tracked: (units: 1, volumes: 0),
      ))
        unit.id,
    ];
    const all = UnitView();
    expect(ids(all), ['0', '1', '2', '3']);
    expect(ids(all.copyWith(finished: Want.without)), ['2', '3']);
    expect(ids(all.copyWith(finished: Want.only)), ['0', '1']);
    expect(ids(all.copyWith(finished: Want.without, bookmarked: Want.only)), [
      '2',
    ]);
    expect(ids(all.copyWith(downloaded: Want.only)), []);
  });

  test('sorts, with what has no number or date at the end', () {
    final units = [
      const MediaUnit(id: 'extra', title: 'b'),
      MediaUnit(id: '3', title: 'c', number: 3, publishedAt: DateTime(2026)),
      MediaUnit(id: '1', title: 'A', number: 1, publishedAt: DateTime(2027)),
    ];
    List<String> ids(UnitView view) => [
      for (final unit in arrangeUnits(
        units,
        view,
        progress: const {},
        bookmarks: const {},
        downloads: const {},
      ))
        unit.id,
    ];
    expect(ids(const UnitView()), ['extra', '3', '1']);
    expect(ids(const UnitView(sort: UnitSort.number)), ['1', '3', 'extra']);
    expect(ids(const UnitView(sort: UnitSort.date)), ['3', '1', 'extra']);
    expect(ids(const UnitView(sort: UnitSort.name)), ['1', 'extra', '3']);
    expect(ids(const UnitView(newestFirst: true)), ['1', '3', 'extra']);

    const byNumber = UnitView(sort: UnitSort.number, newestFirst: true);
    final rows = rowsOf(MediaType.manga, _units([3, 1]), byNumber);
    expect(
      [for (final row in rows) row is MissingUnits ? 'gap' : 'unit'],
      ['unit', 'gap', 'unit'],
    );
    expect(
      rowsOf(
        MediaType.manga,
        _units([3, 1]),
        byNumber.copyWith(missing: false),
      ),
      hasLength(2),
    );
  });

  test('a title can look different from the others', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    const one = (sourceId: 's', entryId: '1', type: MediaType.manga);
    const two = (sourceId: 's', entryId: '2', type: MediaType.manga);
    final preferences = container.read(preferencesProvider.notifier);
    UnitView of(TitleKey key) =>
        UnitView.of(container.read(preferencesProvider), key);

    await preferences.set(Settings.newestFirst(MediaType.manga), true);
    expect(of(one), const UnitView(newestFirst: true));

    const compact = UnitView(
      layout: UnitLayout.compact,
      names: false,
      downloaded: Want.only,
    );
    await compact.saveFor(one, preferences);
    expect(of(one), compact);
    expect(of(two), const UnitView(newestFirst: true));

    await compact.saveForAll(one, preferences);
    expect((of(one), of(two)), (compact, compact));
    // Chosen in the settings afterwards.
    await preferences.set(Settings.layout(MediaType.manga), UnitLayout.grid);
    expect(of(two).layout, UnitLayout.grid);
    expect(UnitView.of(await loadPreferences(db), one).downloaded, Want.only);
  });

  test('expects the next chapter only where they come regularly', () {
    final weekly = [for (var i = 0; i < 6; i++) DateTime(2026, 3, 1 + 7 * i)];
    DateTime? next(MediaDetails details, DateTime now) =>
        expectedNext(details, now: now);
    expect(
      next(_published(weekly), DateTime(2026, 4, 7)),
      DateTime.utc(2026, 4, 12),
    );
    // A few days late is still to be expected.
    expect(
      next(_published(weekly), DateTime(2026, 4, 15)),
      DateTime.utc(2026, 4, 15),
    );
    expect(next(_published(weekly), DateTime(2026, 6)), null);
    expect(
      next(
        _published(weekly, status: PublishStatus.completed),
        DateTime(2026, 4, 7),
      ),
      null,
    );
    expect(
      next(
        _published([
          DateTime(2026),
          DateTime(2026, 1, 3),
          DateTime(2026, 3, 9),
          DateTime(2026, 3, 30),
          DateTime(2026, 6, 2),
        ]),
        DateTime(2026, 6, 3),
      ),
      null,
    );
    // All at once, as when a site was filled.
    expect(
      next(
        _published(List.filled(9, DateTime(2026, 4, 6))),
        DateTime(2026, 4, 7),
      ),
      null,
    );
  });
}
