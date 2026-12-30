import 'package:hoshi/core/sources/open_unit.dart';
import 'package:hoshi/features/reader/reader_chapter.dart';
import 'package:source_api/source_api.dart';

final _details = MediaDetails(
  entry: const MediaEntry(id: 'a', type: MediaType.manga, title: 'A'),
  units: [
    for (var i = 1; i <= 9; i++)
      MediaUnit(id: '$i', title: 'Chapter $i', number: i.toDouble()),
  ],
);

/// Chapter [number] of nine, with [count] pages that cannot be loaded.
ReaderChapter chapterOf(int number, int count) => ReaderChapter(
  OpenUnit(
    key: (sourceId: 's', entryId: 'a', type: MediaType.manga),
    details: _details,
    index: number - 1,
    resumeAt: 0,
  ),
  [
    for (var i = 0; i < count; i++)
      RemoteFile(Uri.parse('http://x/$number/$i')),
  ],
);
