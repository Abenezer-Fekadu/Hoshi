import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/local/episode_index.dart';
import 'package:hoshi/core/local/file_index.dart';
import 'package:source_api/source_api.dart' show MediaType;

List<LocalTitle> index(List<String> paths, {String folder = 'Videos'}) =>
    indexFiles([for (final path in paths) FoundFile(path, '/$path')], folder);

List<(String, double?)> units(LocalTitle title) => [
  for (final unit in title.units) (unit.title, unit.number),
];

void main() {
  test('reads the names of videos', () {
    void reads(
      String file,
      String series,
      int? season,
      double? number, [
      String name = '',
    ]) {
      final found = readEpisodeName(file);
      expect(
        (found.series, found.season, found.number, found.name),
        (series, season, number, name),
        reason: file,
      );
    }

    reads('[Group] Blue Sky - 05 (1080p) [AB12CD34].mkv', 'Blue Sky', null, 5);
    reads('[Group] Blue Sky - 05v2 [1080p].mkv', 'Blue Sky', null, 5);
    reads(
      'Blue.Sky.S02E11.The.Lamp.1080p.WEB-DL.AAC2.0.H.264-X.mkv',
      'Blue Sky',
      2,
      11,
      'The Lamp',
    );
    reads('Blue Sky Episode 12.5 - Home.mp4', 'Blue Sky', null, 12.5, 'Home');
    reads('Blue_Sky_03.avi', 'Blue Sky', null, 3);
    reads('07.mkv', '', null, 7);
    reads('01 - The Ferry.mkv', '', null, 1, 'The Ferry');
    reads('86 - 03 [720p].mkv', '86', null, 3);
    reads(
      'Your Lamp (2016) [BD 1080p].mkv',
      'Your Lamp',
      null,
      null,
      'Your Lamp',
    );
  });

  test('a folder of videos is an anime, with its seasons in order', () {
    final [title] = index([
      'Blue Sky/Season 2/Blue Sky S02E01.mkv',
      'Blue Sky/Season 1/Blue Sky - 10.mkv',
      'Blue Sky/Season 1/Blue Sky - 9.mkv',
      'Blue Sky/Season 1/Blue Sky - 9.srt',
      'Blue Sky/Season 1/Blue Sky - 9.pt-BR.vtt',
      'Blue Sky/Specials/Blue Sky - 01.mkv',
      'Blue Sky/poster.jpg',
      'Blue Sky/scans/1.jpg',
    ]);
    expect((title.name, title.id), ('Blue Sky', 'anime/Blue Sky'));
    expect(title.type, MediaType.anime);
    expect(title.cover?.path, 'Blue Sky/poster.jpg');
    expect(units(title), [
      ('Specials, Episode 1', null),
      ('Season 1, Episode 9', 9),
      ('Season 1, Episode 10', 10),
      // On a list, the second season is another title.
      ('Season 2, Episode 1', null),
    ]);
    expect(title.units[1].files.map((file) => file.path.split('.').last), [
      'mkv',
      'srt',
      'vtt',
    ]);
  });

  test('loose videos belong together by name', () {
    final titles = index([
      '[A] Blue Sky - 01.mkv',
      '[A] Blue Sky - 02.mkv',
      'A Film.mp4',
    ]);
    expect(titles.map((title) => title.name), ['A Film', 'Blue Sky']);
    expect(units(titles.first), [('A Film', null)]);
    expect(units(titles.last), [('Episode 1', 1), ('Episode 2', 2)]);
    // The folder of one anime.
    expect(
      index(['01.mkv', 'Season 2/01.mkv'], folder: 'Sky').single.name,
      'Sky',
    );
  });

  test('anime and manga of the same name stay apart', () {
    final titles = index([
      'Anime/Blue Sky/01.mkv',
      'Manga/Blue Sky/c001.cbz',
      'Manga/Blue Sky/c002/1.png',
      'Red Sea/Red Sea - 01.mkv',
      'Red Sea/Red Sea c001.cbz',
      'Red Sea/back.jpg',
    ]);
    expect(
      titles.map((title) => title.id),
      unorderedEquals([
        'anime/Blue Sky',
        'Blue Sky',
        'anime/Red Sea',
        'Red Sea',
      ]),
    );
    final manga = titles.firstWhere((title) => title.id == 'Blue Sky');
    expect(units(manga), [('Chapter 1', 1), ('Chapter 2', 2)]);
    expect(manga.units.first.id, 'Manga/Blue Sky/c001.cbz');
    final sea = titles.firstWhere((title) => title.id == 'Red Sea');
    expect(units(sea), [('Chapter 1', 1)]);
    // Stored and read again.
    final again = LocalTitle.fromJson(titles.first.toJson());
    expect(again.id, titles.first.id);
  });
}
