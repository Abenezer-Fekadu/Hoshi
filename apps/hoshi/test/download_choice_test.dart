import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/features/details/next_unit.dart';
import 'package:hoshi/features/details/unit_outline.dart';
import 'package:source_api/source_api.dart';

MediaUnit _unit(double? number, {String group = '', DateTime? at}) => MediaUnit(
  id: '$number$group',
  title: 'Chapter $number',
  number: number,
  publishedAt: at,
);

UnitProgress _read(double number, {bool completed = true, int day = 1}) =>
    UnitProgress(
      sourceId: 's',
      entryId: 'e',
      unitId: '$number',
      unitTitle: '',
      position: 1,
      total: 9,
      completed: completed,
      updatedAt: DateTime(2026, 1, day),
    );

Download _download(double number) => Download(
  sourceId: 's',
  entryId: 'e',
  unitId: '$number',
  type: MediaType.manga,
  unitTitle: '',
  state: DownloadState.waiting,
  done: 0,
  total: 0,
  bytes: 0,
  files: '',
  addedAt: DateTime(2026),
);

void main() {
  final units = [for (var i = 1; i <= 65; i++) _unit(i.toDouble())];

  List<double?> next(
    int? most, {
    List<MediaUnit>? of,
    List<UnitProgress> read = const [],
    List<double> have = const [],
    int tracked = 0,
    bool duplicates = true,
  }) => [
    for (final unit in unitsToDownload(
      of ?? units,
      progress: {for (final row in read) row.unitId: row},
      downloads: {for (final number in have) '$number': _download(number)},
      tracked: (units: tracked, volumes: 0),
      most: most,
      duplicates: duplicates,
    ))
      unit.number,
  ];

  test('the next ones begin where somebody is', () {
    expect(next(5), [1, 2, 3, 4, 5]);
    expect(next(5, tracked: 59), [60, 61, 62, 63, 64]);
    expect(next(5, read: [_read(20)]), [21, 22, 23, 24, 25]);
    // One that is open is wanted too.
    expect(next(2, read: [_read(20, completed: false)]), [20, 21]);
    expect(next(5, tracked: 65), isEmpty);
    expect(next(null, tracked: 62), [63, 64, 65]);
  });

  test('asking again goes on after what is there', () {
    expect(next(5, have: [1, 2, 3, 4, 5]), [6, 7, 8, 9, 10]);
    expect(next(1, tracked: 3, have: [4]), [5]);
  });

  test('takes a chapter of several groups once, if that is wanted', () {
    final twice = [_unit(1), _unit(1, group: 'b'), _unit(2)];
    expect(next(2, of: twice), [1, 1]);
    expect(next(2, of: twice, duplicates: false), [1, 2]);
    expect(next(2, of: twice, duplicates: false, have: [1]), [2]);
  });

  test('the newest at the top is turned around', () {
    List<double?> numbers(List<MediaUnit> units) => [
      for (final unit in inReadingOrder(units)) unit.number,
    ];
    expect(numbers(units.reversed.toList()), [for (final u in units) u.number]);
    expect(numbers([_unit(3), _unit(2), _unit(null), _unit(1)]), [
      1,
      null,
      2,
      3,
    ]);
    // The latest ones are often repeated or put first.
    expect(numbers([_unit(9), _unit(1), _unit(2), _unit(3)]), [1, 2, 3, 9]);
    // Two seasons in one list.
    final seasons = [
      _unit(1),
      _unit(2),
      _unit(1, group: 'b'),
      _unit(2, group: 'b'),
    ];
    expect(inReadingOrder(seasons), seasons);
    final dated = [
      _unit(null, at: DateTime(2026, 2)),
      _unit(null, at: DateTime(2026)),
    ];
    expect(inReadingOrder(dated), dated.reversed);
    expect(inReadingOrder([]), isEmpty);
  });

  test('reads the numbers from the names when an extension gives none', () {
    MediaUnit named(String title) => MediaUnit(id: title, title: title);
    final ordered = inReadingOrder([
      for (var i = 77; i >= 1; i--) named('Ch.${'$i'.padLeft(3, '0')}'),
    ]);
    expect(ordered.first.title, 'Ch.001');
    expect(next(3, of: ordered), [1, 2, 3]);
    expect(nextUnit(MediaType.manga, ordered, const {})!.unit.title, 'Ch.001');

    for (final (title, number) in [
      ('Ch.077', 77),
      ('Vol. 2 Chapter 12.5: 3 Days', 12.5),
      ('Solo Leveling Episode 8', 8),
      ('77', 77),
      ('77 - The gate', 77),
      ('100 years later', null),
      ('Arch 5', null),
      ('Special Episode 2', null),
      ('Prologue', null),
    ]) {
      expect(numberIn(title), number, reason: title);
    }
    // One that gives some knows why the others have none.
    expect(inReadingOrder([_unit(1), named('Ch.9')]).last.number, isNull);
  });

  test('says which ones', () {
    expect(spanOf(MediaType.manga, units.sublist(5, 10)), 'Chapter 6 to 10');
    expect(spanOf(MediaType.manga, [units.first]), 'Chapter 1.0');
  });
}
