import 'dart:convert';
import 'dart:io';

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

/// `extensions/lib/site.js`, which reads any site from a description of it.
void main() {
  final library = File('../../extensions/lib/site.js').readAsStringSync();
  late List<http.Request> asked;

  JsMediaSource read(
    Map<String, Object?> site,
    Map<String, Object> answers, {
    List<String> languages = const [],
    Map<String, String> settings = const {},
    String hooks = 'registerSource(site);',
  }) {
    asked = [];
    final source = JsMediaSource.load(
      manifest: SourceManifest.fromJson({
        'id': 'test',
        'name': 'Test',
        'version': 1,
        'apiVersion': 1,
        'language': 'en',
        'languages': languages,
        'types': ['anime', 'manga'],
        'hosts': ['site.test', 'fr.site.test'],
      }),
      script:
          '$library\n'
          'const site = defineSite(${jsonEncode({'baseUrl': 'https://site.test', 'pages': <String, Object?>{}, 'streams': <String, Object?>{}, ...site})});\n'
          '$hooks',
      settings: settings,
      client: MockClient((request) async {
        asked.add(request);
        final answer =
            answers['${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}'] ??
            answers[request.url.path];
        return answer == null
            ? http.Response('', 404)
            : http.Response.bytes(
                utf8.encode(answer is String ? answer : jsonEncode(answer)),
                200,
              );
      }),
    );
    addTearDown(source.dispose);
    return source;
  }

  test('titles without what the person wants gone', () async {
    Future<String> titleWith(Map<String, String> settings) async {
      final source = read(
        {
          'read': 'json',
          'cleanTitles': [
            {'setting': 'clean', 'pattern': r'\((Official|Color)\)'},
            {'pattern': '{settings.own}'},
          ],
          'browse': {'url': '/list', 'id': 'id', 'title': 'name'},
          'details': <String, Object?>{},
        },
        {
          '/list': [
            {'id': '1', 'name': 'Moon (Official) [New]'},
          ],
        },
        settings: settings,
      );
      final page = await source.browse(
        SourceListing.popular,
        MediaType.manga,
        1,
      );
      return page.entries.single.title;
    }

    expect(await titleWith({}), 'Moon (Official) [New]');
    expect(await titleWith({'clean': 'true'}), 'Moon [New]');
    expect(
      await titleWith({'clean': 'false', 'own': r'\[\w{3}\]'}),
      'Moon (Official)',
    );
    // Neither a broken one nor one that takes everything does harm.
    expect(await titleWith({'own': '('}), 'Moon (Official) [New]');
    expect(await titleWith({'own': '.*'}), 'Moon (Official) [New]');
  });

  test('a field that depends on a setting', () async {
    Future<String> titleWith(Map<String, String> settings) async {
      final source = read(
        {
          'read': 'json',
          'browse': {
            'url': '/list',
            'id': 'id',
            'title': [
              {
                'by': 'titles',
                'use': {
                  'english': 'en',
                  'romaji': ['romaji', 'en'],
                },
              },
              'any',
            ],
          },
          'details': <String, Object?>{},
        },
        {
          '/list': [
            {'id': '1', 'en': 'Moon', 'romaji': 'Tsuki', 'any': 'M'},
          ],
        },
        settings: settings,
      );
      final page = await source.browse(
        SourceListing.popular,
        MediaType.manga,
        1,
      );
      return page.entries.single.title;
    }

    expect(await titleWith({'titles': 'romaji'}), 'Tsuki');
    expect(await titleWith({'titles': 'english'}), 'Moon');
    // The first one counts for a setting that is not there.
    expect(await titleWith({}), 'Moon');
  });

  test('a page of HTML', () async {
    final source = read(
      {
        'headers': {'Referer': '{base}/'},
        'browse': {
          'url': {'popular': '/top/{page}', 'latest': '/new/{page}'},
          'items': 'li',
          'next': '.next',
        },
        'search': {'url': '/find?q={query}'},
        'details': {
          'title': 'h1',
          'cover': ['.none@src', 'img@src'],
          'genres': 'i',
          'status': 'b',
          'author': 'p | regex:by (.+)',
          'units': {'items': '.u', 'date': 'em'},
        },
      },
      {
        '/top/1':
            '<li><a href="/m/1">One</a><img src="data:," data-src="/1.jpg">'
            '<li>An advertisement<li><a href="https://site.test/m/2" title="Two">x</a>'
            '<a class=next>',
        '/find': '<li><a href="/m/3">Three</a>',
        '/m/1':
            '<h1>One</h1><img src=1.jpg><p>Written by Somebody</p><b>Finished airing</b>'
            '<i>Drama</i><i>Comedy</i>'
            '<div class=u><a href="/c/3">Vol. 2 Ch. 10.5</a><em>Apr 30, 2026</em></div>'
            '<div class=u><a href="/c/2">Season 2 Episode 3</a><em>2 days ago</em></div>'
            '<div class=u><a href="/c/1">第1話</a><em>1st May 2025</em></div>',
      },
    );
    final page = await source.browse(SourceListing.popular, MediaType.manga, 1);
    expect(page.entries.map((e) => (e.id, e.title)), [
      ('/m/1', 'One'),
      ('/m/2', 'Two'),
    ]);
    expect(page.hasNextPage, isTrue);
    expect('${page.entries.first.cover!.url}', 'https://site.test/1.jpg');
    expect(page.entries.first.cover!.headers, {
      'Referer': 'https://site.test/',
    });

    final found = await source.search('a & b', MediaType.manga, 1);
    expect(asked.last.url.queryParameters, {'q': 'a & b'});
    expect(found.entries.single.title, 'Three');
    expect(found.hasNextPage, isFalse);

    final details = await source.details('/m/1', MediaType.manga);
    expect('${details.entry.cover!.url}', 'https://site.test/m/1.jpg');
    expect(details.author, 'Somebody');
    expect(details.genres, ['Drama', 'Comedy']);
    expect(details.status, PublishStatus.completed);
    expect(details.units.map((u) => (u.id, u.number)), [
      ('/c/1', 1),
      ('/c/2', 3),
      ('/c/3', 10.5),
    ]);
    expect(details.units.first.publishedAt, DateTime(2025, 5));
    expect(details.units.last.publishedAt, DateTime(2026, 4, 30));
    final ago = DateTime.now().difference(details.units[1].publishedAt!);
    expect(ago.inHours, 48);
  });

  test('an API that speaks JSON', () async {
    final source = read(
      {
        'read': 'json',
        'browse': {
          'url': '/api?offset={offset}',
          'items': 'data',
          'id': 'id',
          'title': ['names.en', 'names.ja'],
          'cover': 'image | format:https://site.test/i/{value}',
          'pageSize': 2,
          'total': 'total',
        },
        'details': {
          'url': '/api/{id}',
          'title': 'names.en',
          'genres': 'tags.name',
          'description': 'text | html',
          'units': {
            'url': '/api/{id}/chapters?page={page}',
            'items': 'list',
            'id': 'id',
            'title': 'name',
            'number': 'no',
            'date': 'time',
            'next': 'more',
          },
        },
        'pages': {'url': '/api/pages/{id}', 'items': 'files'},
      },
      {
        '/api': {
          'total': 3,
          'data': [
            {
              'id': 7,
              'names': {'en': 'Seven'},
              'image': '7.jpg',
            },
            {
              'id': 8,
              'names': {'ja': '八'},
            },
          ],
        },
        '/api/7': {
          'names': {'en': 'Seven'},
          'text': 'A <b>bold</b> one',
          'tags': [
            {'name': 'Drama'},
            {'name': 'Comedy'},
          ],
        },
        '/api/7/chapters?page=1': {
          'more': true,
          'list': [
            {'id': 'a', 'name': 'Start', 'no': 1, 'time': 1777507200},
          ],
        },
        '/api/7/chapters?page=2': {
          'more': false,
          'list': [
            {'id': 'b', 'name': 'End', 'no': 2},
          ],
        },
        '/api/pages/a': {
          'files': ['/p/1.jpg', '/p/2.jpg'],
        },
      },
    );
    final first = await source.browse(SourceListing.latest, MediaType.anime, 1);
    expect(first.entries.map((e) => (e.id, e.title)), [
      ('7', 'Seven'),
      ('8', '八'),
    ]);
    expect('${first.entries.first.cover!.url}', 'https://site.test/i/7.jpg');
    expect(first.hasNextPage, isTrue);
    final second = await source.browse(
      SourceListing.latest,
      MediaType.anime,
      2,
    );
    expect(asked.last.url.query, 'offset=2');
    expect(second.hasNextPage, isFalse);

    final details = await source.details('7', MediaType.anime);
    expect(details.description, 'A bold one');
    expect(details.genres, ['Drama', 'Comedy']);
    expect(details.units.map((u) => u.title), ['Start', 'End']);
    expect(details.units.first.publishedAt!.toUtc(), DateTime.utc(2026, 4, 30));
    expect((await source.pages('a')).map((p) => p.url.path), [
      '/p/1.jpg',
      '/p/2.jpg',
    ]);
  });

  test('players inside frames, and videos nobody described', () async {
    final source = read(
      {
        'streams': {'follow': 'iframe@src'},
      },
      {
        '/watch': '<iframe src="/embed/1"></iframe>',
        '/embed/1': r'play("https:\/\/cdn.test\/a\/master.m3u8?t=1")',
      },
    );
    expect(await source.servers('/watch'), isEmpty);
    final stream = (await source.streams('/watch')).single;
    expect('${stream.file.url}', 'https://cdn.test/a/master.m3u8?t=1');
    expect(asked.last.headers['Referer'], 'https://site.test/watch');
  });

  test('the language reaches the site, under the name it uses', () async {
    final site = {
      'baseUrl': {'en': 'https://site.test', 'fr': 'https://fr.site.test'},
      'languageCodes': {'pt-br': 'pt_BR'},
      'browse': {'url': '/{language}', 'items': 'li'},
    };
    Future<Uri> askIn(String language) async {
      final source = read(
        site,
        {'/en': '', '/fr': '', '/pt_BR': ''},
        languages: ['en', 'fr', 'pt-br'],
        settings: {'language': language},
      );
      await source.browse(SourceListing.popular, MediaType.manga, 1);
      return asked.single.url;
    }

    expect('${await askIn('fr')}', 'https://fr.site.test/fr');
    expect('${await askIn('pt-br')}', 'https://site.test/pt_BR');
    expect('${await askIn('xx')}', 'https://site.test/en');
  });

  test('main.js can replace one part', () async {
    final source = read(
      {
        'browse': {'url': '/', 'items': 'li'},
      },
      {'/': '<li><a href="/m/1">One</a>'},
      hooks:
          'registerSource({ ...site, pages: async ({ id }) => '
          '[{ url: "https://site.test" + id }] });',
    );
    expect((await source.pages('/x')).single.url.path, '/x');
    final page = await source.browse(SourceListing.popular, MediaType.manga, 1);
    expect(page.entries, hasLength(1));
  });
}
