import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:source_api/source_api.dart';

void main() {
  late AppDatabase database;
  late LibraryRepository library;

  const TitleKey key = (sourceId: 's', entryId: '/a', type: MediaType.manga);
  const entry = MediaEntry(id: '/a', type: MediaType.manga, title: 'A');
  const one = MediaUnit(id: '/a/1', title: 'Chapter 1');
  const two = MediaUnit(id: '/a/2', title: 'Chapter 2');

  Future<void> read(MediaUnit unit, int page, {bool completed = false}) =>
      library.saveProgress(
        key: key,
        entry: entry,
        unit: unit,
        position: page,
        total: 5,
        completed: completed,
      );

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    library = LibraryRepository(database);
  });
  tearDown(() => database.close());

  test('saving is separate from history', () async {
    await read(one, 2);
    expect(await library.watchLibrary(MediaType.manga).first, isEmpty);
    await library.setSaved(key, entry, true);
    // Opening it again must not remove it from the library.
    await read(one, 3);
    expect(await library.watchLibrary(MediaType.manga).first, hasLength(1));
    expect(await library.watchLibrary(MediaType.anime).first, isEmpty);
    await library.clearHistory();
    expect(await library.watchLibrary(MediaType.manga).first, hasLength(1));
    await library.setSaved(key, entry, false);
    expect(await library.watchLibrary(MediaType.manga).first, isEmpty);
  });

  test('a finished chapter stays finished when reopened', () async {
    await read(one, 5, completed: true);
    await read(one, 1);
    final progress = await library.watchProgress(key).first;
    expect(progress[one.id]!.completed, isTrue);
    expect(progress[one.id]!.position, 1);
  });

  test('bookmarks stay without a history', () async {
    await library.setBookmark(key, entry, one.id, true);
    await library.setBookmark(key, entry, one.id, true);
    await library.setBookmark(key, entry, two.id, true);
    await library.clearHistory();
    expect(await library.watchBookmarks(key).first, {one.id, two.id});
    await library.setBookmark(key, entry, one.id, false);
    expect(await library.watchBookmarks(key).first, {two.id});
  });

  test('marks many at once and tells the list about the last', () async {
    final told = <String>[];
    library = LibraryRepository(
      database,
      onFinished: (_, unit) => told.add(unit.id),
    );
    await read(one, 3);
    await library.finishAll(key, entry, const [
      one,
      MediaUnit(id: 'x', title: 'Chapter 2', number: 2),
      MediaUnit(id: 'y', title: 'Extra'),
    ]);
    final progress = await library.watchProgress(key).first;
    expect(progress.values.every((unit) => unit.completed), isTrue);
    // Where one was is still known.
    expect(progress[one.id]!.position, 3);
    expect(told, ['x']);
  });

  test('history shows each title once', () async {
    await read(one, 5, completed: true);
    await read(two, 1);
    final history = await library.watchHistory().first;
    expect(history, hasLength(1));
    await library.removeFromHistory(key);
    expect(await library.watchHistory().first, isEmpty);
  });
}
