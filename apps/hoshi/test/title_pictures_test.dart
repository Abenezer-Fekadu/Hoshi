import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/tracking/title_pictures.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

CatalogMedia _media(int id, String name) => CatalogMedia(
  ids: MediaIds(anilist: id),
  type: MediaType.manga,
  titles: MediaTitles(romaji: name),
  cover: RemoteFile(Uri.parse('https://img/$id.jpg')),
);

class _Catalogue implements Catalogue {
  final asked = <Object>[];
  var fails = false;

  @override
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids) async {
    asked.add([...ids]);
    if (fails) throw const TrackerException('No');
    return [
      for (final id in ids)
        if (id < 100) _media(id, 'Title $id'),
    ];
  }

  @override
  Future<CatalogPage> search(
    String query,
    MediaType type,
    int page, {
    SearchFilters filters = const SearchFilters(),
    Iterable<int> without = const [],
  }) async {
    asked.add(query);
    return CatalogPage([
      _media(1, 'Moon Story 2'),
      _media(2, 'Moon Story'),
    ], hasNextPage: false);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('asks once for a whole list and remembers the answer', () async {
    final catalogue = _Catalogue();
    var now = DateTime(2026);
    final finder = PictureFinder(catalogue, db, now: () => now);
    final found = await Future.wait([
      for (final id in [1, 2, 200, 2]) finder.byId(MediaType.manga, id),
    ]);
    expect(catalogue.asked, [
      [1, 2, 200],
    ]);
    expect(found.map((f) => f.cover?.url.path), [
      '/1.jpg',
      '/2.jpg',
      null,
      '/2.jpg',
    ]);
    await finder.byId(MediaType.manga, 1);
    expect(catalogue.asked, hasLength(1));

    // Old pictures are better than none while nobody answers.
    now = DateTime(2026, 6);
    catalogue.fails = true;
    final kept = await finder.byId(MediaType.manga, 1);
    expect(kept.cover?.url.path, '/1.jpg');
    expect(catalogue.asked, hasLength(2));
  });

  test('by name only when that leaves no doubt', () async {
    final finder = PictureFinder(_Catalogue(), db);
    final found = await finder.byName(MediaType.manga, 'moon story!');
    expect(found.cover?.url.path, '/2.jpg');
    expect((await finder.byName(MediaType.manga, 'Moon')).cover, isNull);
  });

  test('a cover that was known stays when a site gives none', () async {
    final library = LibraryRepository(db);
    const key = (sourceId: 's', entryId: 'a', type: MediaType.manga);
    MediaEntry entry(RemoteFile? cover) =>
        MediaEntry(id: 'a', type: MediaType.manga, title: 'A', cover: cover);
    final cover = RemoteFile(Uri.parse('https://x/a'), headers: {'a': 'b'});
    await library.remember(key, entry(cover));
    await library.remember(key, entry(null));
    final saved = (await library.watchTitle(key).first)!.cover!;
    expect(saved.url, cover.url);
    expect(saved.headers, {'a': 'b'});
  });
}
