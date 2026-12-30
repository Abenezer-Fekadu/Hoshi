import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/local/original_covers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

CatalogMedia _media(int id, String name) => CatalogMedia(
  ids: MediaIds(anilist: id),
  type: MediaType.manga,
  titles: MediaTitles(english: name),
  cover: RemoteFile(Uri.parse('https://covers.example/$id.jpg')),
);

class _Catalogue implements Catalogue {
  final searches = <String>[];
  var away = false;

  @override
  Future<CatalogPage> search(
    String query,
    MediaType type,
    int page, {
    SearchFilters filters = const SearchFilters(),
    Iterable<int> without = const [],
  }) async {
    if (away) throw const TrackerException('Away', temporary: true);
    searches.add(query);
    return CatalogPage([
      _media(1, 'Blue Sky 2'),
      if (query == 'Blue Sky') _media(2, 'Blue Sky'),
    ], hasNextPage: false);
  }

  @override
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids) async => [
    for (final id in ids) _media(id, 'Picked'),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('reads the name out of a folder', () {
    for (final (folder, name) in [
      ('Blue Sky (2003) [Digital]', 'Blue Sky'),
      ('Blue_Sky v01-12', 'Blue Sky'),
      ('Blue Sky Vol. 3', 'Blue Sky'),
      ('20th Century Boys', '20th Century Boys'),
      ('Area 51', 'Area 51'),
    ]) {
      expect(plainName(folder), name);
    }
  });

  test('finds covers, keeps them, and believes the person', () async {
    final temp = await Directory.systemTemp.createTemp('hoshi_covers');
    addTearDown(() => temp.delete(recursive: true));
    final catalogue = _Catalogue();
    OriginalCovers open() => OriginalCovers(
      () async => temp,
      catalogue,
      MockClient((request) async => http.Response(request.url.path, 200)),
      (_) async {},
    );
    Future<Map<String, String>> find([
      Map<String, int> links = const {},
    ]) async {
      final found = <String, String>{};
      await for (final (name, cover) in open().find([
        ('Blue Sky (2003)', 'Blue Sky (2003)', MediaType.manga),
        ('Unknown', 'Unknown', MediaType.manga),
      ], links)) {
        found[name] = await File.fromUri(cover.url).readAsString();
      }
      return found;
    }

    catalogue.away = true;
    expect(await find(), isEmpty);
    catalogue.away = false;
    expect(await find(), {'Blue Sky (2003)': '/2.jpg'});
    expect(catalogue.searches, ['Blue Sky', 'Unknown']);
    // Neither is looked for again.
    expect(await find(), isEmpty);
    expect(catalogue.searches, hasLength(2));
    expect(await open().kept(['Blue Sky (2003)', 'Unknown'], {}), hasLength(1));

    expect(await find({'Unknown': 9, 'Blue Sky (2003)': 8}), {
      'Unknown': '/9.jpg',
      'Blue Sky (2003)': '/8.jpg',
    });
  });
}
