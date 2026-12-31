import 'dart:convert';
import 'dart:io';

import 'package:extension_cli/bundle.dart';
import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_kit/catalog.dart';
import 'package:server_kit/server.dart';
import 'package:source_api/source_api.dart';

/// The server kit and the extension that goes with it, over a real connection.
void main() {
  // `flutter test` answers every request with an error unless told not to.
  HttpOverrides.global = null;
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('hoshi_kit'));
  tearDown(() => root.deleteSync(recursive: true));

  void put(String path, [String text = 'x']) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  Map<String, Object?> only(Catalog catalog) => catalog.titles.single;
  List<Object?> units(Map<String, Object?> title, String key) => [
    for (final unit in title['units']! as List) (unit as Map)[key],
  ];

  group('the catalog', () {
    test('puts chapters and pages in the order people expect', () {
      for (final chapter in ['Chapter 10', 'Chapter 9.5', 'Ch. 9 - The Sea']) {
        put('Moon #1/$chapter/10.jpg');
        put('Moon #1/$chapter/2.jpg');
      }
      put('Moon #1/cover.png');
      put('Moon #1/.DS_Store');
      final moon = only(buildCatalog(root));
      expect(units(moon, 'number'), [9, 9.5, 10]);
      expect(units(moon, 'title'), [
        'Ch. 9 - The Sea',
        'Chapter 9.5',
        'Chapter 10',
      ]);
      expect(moon['cover'], 'Moon%20%231/cover.png');
      expect((units(moon, 'pages').last! as List).first, endsWith('/2.jpg'));
    });

    test('finds the numbers of episodes, not those next to them', () {
      put('Area 88/[Group] Area 88 - 02 [1080p].mkv');
      put('Area 88/Area.88.S01E01.x264.mkv');
      put('Film 2049/Film 2049.mp4');
      final [area, film] = buildCatalog(root).titles;
      expect(units(area, 'number'), [1, 2]);
      expect(units(area, 'title').last, 'Episode 2');
      expect(units(film, 'number'), [1]);
      expect(film.containsKey('cover'), isFalse);
    });

    test('keeps seasons apart, although their numbers come twice', () {
      for (final season in [1, 2]) {
        put('Show/Season $season/Episode 1.mp4');
      }
      final show = only(buildCatalog(root));
      expect(units(show, 'title'), [
        'Season 1, Episode 1',
        'Season 2, Episode 1',
      ]);
      expect(units(show, 'number'), [null, null]);
    });

    test('remembers what was there before', () {
      put('Moon/1/1.jpg');
      final before = buildCatalog(root, now: DateTime.utc(2026));
      put(catalogName, jsonEncode(before.titles));
      put('Moon/2/1.jpg');
      final now = only(buildCatalog(root, now: DateTime.utc(2027)));
      expect(units(now, 'added'), [
        startsWith('2026-01-01'),
        startsWith('2027-01-01'),
      ]);
    });

    test('says what it cannot use', () {
      put('Moon/Chapter 1.cbz');
      put('Moon/title.json', '{"status": "done", "author": "Me"}');
      put('Show.mp4');
      put('Sun/title.json', '{');
      put('Sun/1/1.jpg');
      final (:titles, :problems) = buildCatalog(root);
      expect(titles.single['title'], 'Sun');
      expect(problems, [
        startsWith('Moon/Chapter 1.cbz: Unpack it'),
        contains('"status" is one of'),
        'Moon: No pictures or videos in it',
        startsWith('Show.mp4: Put it into a folder'),
        startsWith('Sun/title.json: Not valid JSON'),
      ]);
    });
  });

  group('the extension', () {
    late HttpServer server;
    late JsMediaSource source;

    setUp(() async {
      put('Café Lune #1/Chapter 1/001.jpg', 'first page');
      put('Café Lune #1/title.json', '{"author": "Zoë", "genres": ["Drama"]}');
      put('Sun/1/1.jpg');
      put('Show/Episode 1.mp4', '0123456789');
      put('Show/Episode 1.en.srt', 'Hello');
      put('Show/Episode 1.srt', 'Hello');
      put('Show/Episode 10.en.srt', 'Hello');
      put('secret.txt');
      put('.hidden/a.jpg');
      writeCatalog(root);
      server = await serve(root, port: 0, address: 'localhost');
      final (:manifest, :script) = Bundler(
        Directory('../../extensions'),
      ).bundle('myserver');
      source = JsMediaSource.load(
        manifest: manifest,
        script: script,
        settings: {'address': 'http://localhost:${server.port}/'},
      );
    });
    tearDown(() async {
      source.dispose();
      await server.close(force: true);
    });

    Future<(int, String)> get(Uri url, {String? range}) async {
      final client = HttpClient();
      final request = await client.getUrl(url);
      if (range != null) request.headers.set('range', range);
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      client.close();
      return (response.statusCode, text);
    }

    test('shows, finds and reads a manga', () async {
      final all = await source.browse(SourceListing.latest, MediaType.manga, 1);
      expect(all.entries, hasLength(2));
      expect(all.hasNextPage, isFalse);
      final found = await source.search('cafe', MediaType.manga, 1);
      final details = await source.details(
        found.entries.single.id,
        MediaType.manga,
      );
      expect(details.entry.title, 'Café Lune #1');
      expect(details.author, 'Zoë');
      expect(details.genres, ['Drama']);
      expect(details.units.single.publishedAt, isNotNull);
      final pages = await source.pages(details.units.single.id);
      expect(await get(pages.single.url), (200, 'first page'));
    });

    test('offers filters for what the titles have', () async {
      final filters = await source.filters(MediaType.manga);
      expect(
        [for (final filter in filters) filter.key],
        // No title says whether it is complete.
        ['author', 'genre', 'order'],
      );
      Future<List<String>> having(Map<String, List<String>> chosen) async => [
        for (final entry in (await source.search(
          '',
          MediaType.manga,
          1,
          filters: FilterChoices(chosen),
        )).entries)
          entry.title,
      ];
      expect(
        await having({
          'genre': ['Drama'],
        }),
        ['Café Lune #1'],
      );
      expect(
        await having({
          'not:genre': ['Drama'],
        }),
        ['Sun'],
      );
      expect(
        await having({
          'author': ['zoe'],
        }),
        ['Café Lune #1'],
      );
    });

    test('plays an episode, from any place in it', () async {
      final streams = await source.streams('Show/Episode 1.mp4');
      final VideoStream(:file, :subtitles) = streams.single;
      expect(subtitles.map((s) => (s.label, s.language)), [
        ('en', 'en'),
        ('Subtitles', null),
      ]);
      expect(await get(subtitles.first.file.url), (200, 'Hello'));
      expect(await get(file.url, range: 'bytes=4-6'), (206, '456'));
      expect(await get(file.url, range: 'bytes=7-'), (206, '789'));
      expect(await get(file.url, range: 'bytes=-2'), (206, '89'));
      expect((await get(file.url, range: 'bytes=10-')).$1, 416);
    });

    test('offers nothing else', () async {
      for (final path in ['secret.txt', '.hidden/a.jpg', '..%2Fa.jpg', '']) {
        final url = Uri.parse('http://localhost:${server.port}/$path');
        expect((await get(url)).$1, 404, reason: path);
      }
    });

    test('explains what is wrong', () async {
      Future<void> says(String text) => expectLater(
        source.details('Gone', MediaType.manga),
        throwsA(
          isA<SourceException>().having(
            (e) => e.message,
            'text',
            contains(text),
          ),
        ),
      );
      await says('not on your server any more');
    });

    test('explains a missing catalog', () async {
      File('${root.path}/$catalogName').deleteSync();
      await expectLater(
        source.browse(SourceListing.popular, MediaType.manga, 1),
        throwsA(
          isA<SourceException>().having(
            (e) => e.message,
            'text',
            contains('no catalog.json'),
          ),
        ),
      );
    });
  });
}
