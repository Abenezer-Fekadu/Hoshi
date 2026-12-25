import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/local/file_index.dart';

List<LocalManga> index(List<String> paths, {String folder = 'Manga'}) =>
    indexFiles([for (final path in paths) FoundFile(path, '/$path')], folder);

List<(String, double?)> chapters(LocalManga manga) => [
  for (final unit in manga.units) (unit.title, unit.number),
];

void main() {
  test('a folder is a manga, its archives and folders are chapters', () {
    final found = index([
      'Blue Sky/Blue Sky c010.cbz',
      'Blue Sky/Blue Sky c009.5 (2020) [Group].cbr',
      'Blue Sky/9.zip',
      'Blue Sky/cover.jpg',
      'Blue Sky/notes.txt',
      '.trash/x.cbz',
      'Other/Chapter 2/002.png',
      'Other/Chapter 2/010.png',
      'Other/Chapter 1 - The Start/1.png',
      'Other/Chapter 1 - The Start/.nomedia',
      'Single/1.jpg',
      'Single/2.jpg',
      'Empty/readme.md',
    ]);
    expect([for (final m in found) m.name], ['Blue Sky', 'Other', 'Single']);
    expect(chapters(found[0]), [
      ('Chapter 9', 9),
      ('Chapter 9.5', 9.5),
      ('Chapter 10', 10),
    ]);
    expect(found[0].cover?.path, 'Blue Sky/cover.jpg');
    expect(chapters(found[1]), [
      ('Chapter 1 - The Start', 1),
      ('Chapter 2', 2),
    ]);
    expect(found[1].units.last.files, hasLength(2));
    expect(chapters(found[2]), [('Single', null)]);
  });

  test('a volume does not count as one chapter', () {
    final manga = index([
      'A/A v02.cbz',
      'A/A v01.cbz',
      'A/Volume 3/Chapter 20.zip',
      'A/A v04 c30.zip',
    ]).single;
    expect(chapters(manga), [
      ('Volume 1', null),
      ('Volume 2', null),
      ('Volume 4, Chapter 30', 30),
      ('Volume 3, Chapter 20', 20),
    ]);
  });

  test('chapters that start over in every volume stay in order', () {
    final manga = index([
      'A/Vol 2/Ch 1.cbz',
      'A/Vol 1/Ch 2.cbz',
      'A/Vol 1/Ch 1.cbz',
    ]).single;
    expect(
      [for (final unit in manga.units) unit.title],
      ['Volume 1, Chapter 1', 'Volume 1, Chapter 2', 'Volume 2, Chapter 1'],
    );
  });

  test('loose files belong together by name', () {
    final found = index([
      'One Piece v01.cbz',
      'One Piece v02 (2003).cbz',
      '20th Century Boys 01.cbz',
      '20th Century Boys 02.cbz',
      'A Short Story.zip',
    ]);
    expect(
      {for (final manga in found) manga.name: manga.units.length},
      {'20th Century Boys': 2, 'A Short Story': 1, 'One Piece': 2},
    );
  });

  test('the folder of a single manga works too', () {
    for (final paths in [
      ['Chapter 1.cbz', 'Chapter 2.cbz'],
      ['01.cbz', '02.cbz'],
      ['Chapter 1/1.png', 'Chapter 2/1.png'],
    ]) {
      final manga = index(paths, folder: 'My Manga').single;
      expect(manga.name, 'My Manga');
      expect(chapters(manga), [('Chapter 1', 1), ('Chapter 2', 2)]);
    }
  });

  test('the index can be stored', () {
    final manga = index(['A/cover.png', 'A/c1.cbz', 'A/c2/1.png']).single;
    final back = LocalManga.fromJson(manga.toJson());
    expect(back.toJson(), manga.toJson());
    expect(back.units.first.isArchive, isTrue);
  });
}
