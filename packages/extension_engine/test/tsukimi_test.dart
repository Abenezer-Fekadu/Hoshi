import 'dart:convert';
import 'dart:io';

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:practice_site/practice_site.dart';
import 'package:source_api/source_api.dart';

/// Installs the first extension from its repository and runs it against the
/// real practice site: nothing here is mocked.
void main() {
  late HttpServer server;
  late String site;
  late SourceManifest manifest;
  late String script;
  late JsMediaSource source;

  setUpAll(() async {
    server = await servePracticeSite(
      contentDir: '../../tools/practice_site/content',
      extensionsDir: '../../extensions',
    );
    site = 'http://localhost:${server.port}';
    final client = RepositoryClient(http.Client());
    final index = await client.fetchIndex(
      Uri.parse('$site/extensions/index.json'),
    );
    final listing = index.extensions.singleWhere(
      (e) => e.manifest.id == 'tsukimi',
    );
    manifest = listing.manifest;
    script = await client.download(listing);
  });
  tearDownAll(() => server.close(force: true));

  JsMediaSource load([Map<String, String> settings = const {}]) =>
      JsMediaSource.load(
        manifest: manifest,
        script: script,
        settings: {'baseUrl': site, ...settings},
      );
  setUp(() => source = load());
  tearDown(() => source.dispose());

  for (final type in MediaType.values) {
    test('pages through every $type title once', () async {
      final ids = <String>[];
      var page = 1;
      while (true) {
        final result = await source.browse(SourceListing.popular, type, page++);
        ids.addAll(result.entries.map((e) => e.id));
        expect(result.entries.map((e) => e.type), everyElement(type));
        if (!result.hasNextPage) break;
      }
      expect(ids, hasLength(12));
      expect(ids.toSet(), hasLength(12));
    });

    test('every $type cover and detail page loads', () async {
      final page = await source.browse(SourceListing.latest, type, 1);
      for (final entry in page.entries) {
        expect((await http.get(entry.cover!.url)).statusCode, 200);
        final details = await source.details(entry.id, type);
        expect(details.entry.title, entry.title);
        expect(details.description, isNotEmpty);
        expect(details.genres, isNotEmpty);
        expect(details.status, isNot(PublishStatus.unknown));
        expect(details.units.map((u) => u.number), [1, 2, 3]);
        expect(details.units.first.publishedAt, DateTime(2026, 6, 11));
      }
    });
  }

  test('search finds titles and handles no results', () async {
    final found = await source.search('moth', MediaType.manga, 1);
    expect(found.entries.single.title, 'Moth Hour');
    final none = await source.search('zz & zz', MediaType.manga, 1);
    expect(none.entries, isEmpty);
  });

  test('chapter images load only with the headers it supplies', () async {
    final pages = await source.pages('/manga/moth-hour/2');
    expect(pages, hasLength(5));
    final first = pages.first;
    expect((await http.get(first.url)).statusCode, 403);
    final image = await http.get(first.url, headers: first.headers);
    expect(image.headers['content-type'], 'image/jpeg');
  });

  test('each server has its own qualities, and one is down', () async {
    const episode = '/anime/copperwing/1';
    final servers = await source.servers(episode);
    expect(servers.map((s) => s.label), [
      'Moon, Subtitled',
      'Star, Dubbed',
      'Comet, Subtitled',
    ]);
    final [moon, star, comet] = servers;
    final streams = await source.streams(episode, server: moon.id);
    expect(streams.map((s) => (s.label, s.height)), [
      ('720p', 720),
      ('360p', 360),
    ]);
    expect(streams.first.subtitles.map((s) => s.label), [
      'English',
      'Français',
    ]);
    final video = await http.get(
      streams.first.file.url,
      headers: {...streams.first.file.headers, 'range': 'bytes=0-9'},
    );
    expect(video.statusCode, 206);
    expect(await source.streams(episode, server: star.id), hasLength(1));
    await expectLater(
      source.streams(episode, server: comet.id),
      throwsA(isA<SourceException>()),
    );
    // As versions of the app before 0.4.0 ask.
    expect(await source.streams(episode), hasLength(2));
  });

  test('speaks the chosen language', () async {
    final french = load({'language': 'fr'});
    addTearDown(french.dispose);
    final details = await french.details(
      '/manga/nine-hundred-steps',
      MediaType.manga,
    );
    expect(details.units.first.title, 'Chapitre 1');
    expect(details.units.first.number, 1);
    expect(details.units.first.webUrl?.path, details.units.first.id);
    expect(details.status, PublishStatus.completed);
  });

  test('a missing title gives a readable error', () {
    expect(
      source.details('/manga/nope', MediaType.manga),
      throwsA(
        isA<SourceException>().having(
          (e) => e.message,
          'message',
          contains('HTTP 404'),
        ),
      ),
    );
  });

  test('parallel calls do not disturb each other', () async {
    final results = await Future.wait([
      for (final slug in ['moth-hour', 'orbit-kitchen', 'quiet-thunder'])
        source.details('/manga/$slug', MediaType.manga),
    ]);
    expect(results.map((d) => d.entry.title), [
      'Moth Hour',
      'Orbit Kitchen',
      'Quiet Thunder',
    ]);
  });

  test('the published index matches the extension files', () {
    final result = Process.runSync('dart', [
      'run',
      'extension_cli:build_index',
      '--check',
    ], workingDirectory: Directory('../..').absolute.path);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(
      jsonDecode(File('../../extensions/index.json').readAsStringSync()),
      isA<Map<String, Object?>>(),
    );
  });

  test('narrows titles down by what the site offers', () async {
    final filters = await source.filters(MediaType.manga);
    expect(filters.map((f) => (f.key, f.kind, f.canExclude)), [
      ('genre', FilterKind.many, true),
      ('status', FilterKind.one, false),
    ]);
    final genre = filters.first.options.first.value;
    Future<Set<String>> find(Map<String, List<String>> choices) async => {
      for (var page = 1; page < 3; page++)
        for (final entry in (await source.search(
          '',
          MediaType.manga,
          page,
          filters: FilterChoices(choices),
        )).entries)
          entry.id,
    };
    final wanted = await find({
      'genre': [genre],
    });
    final others = await find({
      'not:genre': [genre],
    });
    expect(wanted, isNotEmpty);
    expect(others, isNotEmpty);
    expect(wanted.intersection(others), isEmpty);
    expect(wanted.union(others), hasLength(12));
    final details = await source.details(wanted.first, MediaType.manga);
    expect(details.genres, contains(genre));
  });

  test('knows the links of the site', () async {
    final page = await source.browse(SourceListing.popular, MediaType.anime, 1);
    final id = page.entries.first.id;
    expect(await source.locate(Uri.parse('$site$id/2?from=mail')), (
      id: id,
      type: MediaType.anime,
    ));
    expect(await source.locate(Uri.parse('$site/search?q=a')), isNull);
    expect(await source.locate(Uri.parse('https://other.test$id')), isNull);
  });
}
