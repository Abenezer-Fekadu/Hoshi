import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/local/file_index.dart';
import 'package:hoshi/core/local/list_match.dart';
import 'package:hoshi/core/tracking/tracked.dart';
import 'package:hoshi/features/details/next_unit.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

ListItem _item(int id, String name) => ListItem(
  CatalogMedia(
    ids: MediaIds(anilist: id),
    type: MediaType.manga,
    titles: MediaTitles(romaji: name),
  ),
  ListEntry(id: id, status: ListStatus.current, progress: 5),
);

void main() {
  final list = [
    _item(1, 'One Piece'),
    _item(2, '20th Century Boys'),
    _item(3, 'Monster'),
    _item(4, 'Twins'),
    _item(5, 'Twins'),
  ];

  test('files are matched with the list by their name', () {
    final found = matchNames([
      '[Group] One Piece (2020)',
      '20th century boys',
      'Monster Hunter',
      'Twins',
    ], list);
    expect(found.map((name, ids) => MapEntry(name, ids.anilist)), {
      '[Group] One Piece (2020)': 1,
      '20th century boys': 2,
    });
    expect(matchNames(['One Piece'], list, taken: {1}), isEmpty);
  });

  test('chapters and whole volumes count as read by the list', () {
    final manga = indexFiles([
      for (final name in ['Vol 1', 'Vol 2', 'Vol 3', 'c021', 'c022', 'v4 c023'])
        FoundFile('Boys/$name.cbz', name),
    ], 'Manga').single;
    const Tracked tracked = (units: 22, volumes: 2);
    expect(
      {
        for (final unit in manga.units)
          if (isTracked(unit.number, unit.volume, tracked)) unit.title,
      },
      {'Volume 1', 'Volume 2', 'Chapter 21', 'Chapter 22'},
    );
    final units = [
      for (final n in [1.0, 2.0, 3.0])
        MediaUnit(id: '$n', title: 'Volume ${n.round()}', volume: n),
    ];
    expect(
      nextUnit(MediaType.manga, units, const {}, tracked: tracked)!.label,
      'Next: Volume 3',
    );
    // An index from before volumes were noted is still read.
    final old = manga.units.first.toJson()..remove('volume');
    expect(LocalUnit.fromJson(old).volume, isNull);
  });
}
