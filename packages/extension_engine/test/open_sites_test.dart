import 'dart:convert';
import 'dart:io';

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

/// The extensions for real sites, against answers in the form those sites give.
void main() {
  MediaSource load(
    String id,
    Object? Function(Uri url) answer, {
    Map<String, String> settings = const {},
  }) {
    final folder = '../../extensions/$id';
    final manifest = SourceManifest.fromJson(
      jsonDecode(File('$folder/manifest.json').readAsStringSync()),
    );
    final source = JsMediaSource.load(
      manifest: manifest,
      script: File('$folder/main.js').readAsStringSync(),
      settings: {...manifest.defaultSettings, ...settings},
      client: MockClient(
        (request) async => http.Response.bytes(
          utf8.encode(jsonEncode(answer(request.url))),
          200,
        ),
      ),
    );
    addTearDown(source.dispose);
    return source;
  }

  group('Internet Archive', () {
    late Uri asked;
    MediaSource archive() => load('archive', (url) {
      asked = url;
      if (url.path == '/advancedsearch.php') {
        return {
          'response': {
            'numFound': 31,
            'docs': [
              {'identifier': 'moth', 'title': 'Moth Hour'},
              {
                'identifier': 'untitled',
                'title': ['Two', 'names'],
              },
            ],
          },
        };
      }
      if (url.path == '/metadata/gone') return <String, Object?>{};
      return {
        'metadata': {
          'identifier': 'moth',
          'title': 'Moth Hour',
          'creator': ['A. Painter', 'Another'],
          'description': 'A <b>moth</b>.',
          'subject': ['comics; insects', 'night'],
          'publicdate': '2011-03-18 22:07:02',
          'imagecount': '3',
        },
        'files': [
          {
            'name': 'reels/02 The_End.avi',
            'source': 'original',
            'format': 'Cinepack',
          },
          {
            'name': 'reels/02 The_End.ogv',
            'source': 'derivative',
            'original': 'reels/02 The_End.avi',
            'format': 'Ogg Video',
            'height': '480',
          },
          {
            'name': 'reels/02 The_End.mp4',
            'source': 'derivative',
            'original': 'reels/02 The_End.avi',
            'format': 'h.264',
            'height': '360',
          },
          {'name': '01.mp4', 'source': 'original', 'format': 'MPEG4'},
          {'name': 'cover.jpg', 'source': 'original', 'format': 'JPEG'},
        ],
      };
    });

    test('lists only what is old or curated', () async {
      final source = archive();
      final page = await source.browse(
        SourceListing.popular,
        MediaType.manga,
        1,
      );
      expect(page.entries.map((entry) => entry.title), ['Moth Hour', 'Two']);
      expect(page.hasNextPage, isTrue);
      expect(asked.queryParameters['q'], contains('year:[1800 TO 1930]'));

      final last = await source.search('Moth: "Hour" (OR)', MediaType.anime, 2);
      expect(last.hasNextPage, isFalse);
      // Nobody can search their way out of the filter.
      expect(
        asked.queryParameters['q'],
        endsWith('AND title:(Moth AND Hour AND OR)'),
      );
      expect(asked.queryParameters['q'], contains('classic_cartoons'));
      expect((await source.search('?!', MediaType.anime, 1)).entries, isEmpty);
    });

    test('a video has one episode per upload', () async {
      final source = archive();
      final details = await source.details('moth', MediaType.anime);
      expect(details.author, 'A. Painter');
      expect(details.description, 'A moth.');
      expect(details.genres, ['comics', 'insects', 'night']);
      expect(details.units.map((unit) => unit.title), ['01', '02 The End']);

      final streams = await source.streams(details.units.last.id);
      expect(streams.map((stream) => stream.label), [
        '360p h.264',
        '480p Ogg Video',
      ]);
      expect(
        '${streams.first.file.url}',
        'https://archive.org/download/moth/reels/02%20The_End.mp4',
      );
    });

    test('a comic has as many pages as were scanned', () async {
      final source = archive();
      final details = await source.details('moth', MediaType.manga);
      final pages = await source.pages(details.units.single.id);
      expect(pages, hasLength(3));
      expect(
        '${pages.first.url}',
        'https://archive.org/download/moth/page/n0_w1200.jpg',
      );
      await expectLater(
        source.details('gone', MediaType.manga),
        throwsA(isA<SourceException>()),
      );
    });
  });

  test('Pepper&Carrot in the chosen language, or English', () async {
    final source = load(
      'peppercarrot',
      (_) => [
        {
          'name': 'ep01_Potion-of-Flight',
          'total_pages': 2,
          'translated_languages': ['en', 'ja'],
        },
        {
          'name': 'ep02_Rainbow-potions',
          'total_pages': 1,
          'translated_languages': ['en'],
        },
      ],
      settings: {'language': 'ja'},
    );
    final found = await source.search('Pepper & Carrot', MediaType.manga, 1);
    expect(found.entries, hasLength(1));
    expect(
      (await source.search('Berserk', MediaType.manga, 1)).entries,
      isEmpty,
    );

    final details = await source.details(
      found.entries.single.id,
      MediaType.manga,
    );
    expect(details.units.map((unit) => unit.title), [
      '1. Potion of Flight',
      '2. Rainbow potions',
    ]);
    final first = await source.pages(details.units.first.id);
    expect(first, hasLength(3));
    expect(
      first.last.url.path,
      endsWith('/ja_Pepper-and-Carrot_by-David-Revoy_E01P02.jpg'),
    );
    final second = await source.pages(details.units.last.id);
    expect(second.first.url.path, contains('/en_'));
  });
}
