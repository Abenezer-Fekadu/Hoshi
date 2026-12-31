import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/backup/backup_service.dart';
import 'package:hoshi/core/category_repository.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/note_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:source_api/source_api.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

const TitleKey _key = (sourceId: 's', entryId: '/a', type: MediaType.manga);
const _entry = MediaEntry(id: '/a', type: MediaType.manga, title: 'A');

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase from;
  late AppDatabase to;

  setUp(() {
    from = AppDatabase(NativeDatabase.memory());
    to = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() async {
    await from.close();
    await to.close();
  });

  Future<void> read(AppDatabase database, int page, {bool completed = false}) =>
      LibraryRepository(database).saveProgress(
        key: _key,
        entry: _entry,
        unit: const MediaUnit(id: '/a/1', title: 'Chapter 1'),
        position: page,
        total: 9,
        completed: completed,
      );

  Future<void> prefer(AppDatabase database, String key, String value) =>
      database
          .into(database.preferences)
          .insertOnConflictUpdate(
            PreferencesCompanion.insert(key: key, value: value),
          );

  Future<Backup> move() async {
    final service = BackupService(to);
    final backup = service.read(
      utf8.encode(await BackupService(from).create()),
    );
    await service.restore(backup);
    return backup;
  }

  test('opens a database of an older version', () async {
    final raw = sqlite3.openInMemory();
    addTearDown(raw.close);
    AppDatabase open() =>
        AppDatabase(NativeDatabase.opened(raw, closeUnderlyingOnClose: false));
    final old = open();
    await read(old, 3);
    for (final table in const [
      'bookmarks',
      'follows',
      'release_marks',
      'releases',
      'notices',
      'favourites',
      'notes',
    ]) {
      await old.customStatement('DROP TABLE $table');
    }
    for (final column in const ['folder', 'quality']) {
      await old.customStatement('ALTER TABLE downloads DROP COLUMN $column');
    }
    for (final column in const ['back_to', 'back_from']) {
      await old.customStatement(
        'ALTER TABLE pending_updates DROP COLUMN $column',
      );
    }
    await old.customStatement('PRAGMA user_version = 4');
    await old.close();

    final updated = open();
    final library = LibraryRepository(updated);
    await library.setBookmark(_key, _entry, '/a/1', true);
    expect(await library.watchBookmarks(_key).first, {'/a/1'});
    expect(await library.watchProgress(_key).first, hasLength(1));
    expect(await updated.select(updated.releases).get(), isEmpty);
    await updated.close();
  });

  test('brings everything to another device', () async {
    await LibraryRepository(from).setSaved(_key, _entry, true);
    await read(from, 4);
    await LibraryRepository(from).setBookmark(_key, _entry, '/a/1', true);
    await NoteRepository(from).write(_key, '# Mine');
    final categories = CategoryRepository(from);
    final cosy = await categories.create('Cosy');
    await categories.put((sourceId: 's', entryId: '/a'), cosy, inside: true);
    await prefer(from, Settings.homeParts.key, 'list-$cosy,-saved');
    await prefer(from, Settings.pureBlack.key, 'true');
    await prefer(from, Settings.appLock.key, 'true');

    // The same category under another number.
    await CategoryRepository(to).create('Other');
    await CategoryRepository(to).create('cosy');

    final backup = await move();
    expect((backup.titles, backup.units, backup.categories), (1, 1, 1));

    expect(await NoteRepository(to).read(_key), '# Mine');
    final library = LibraryRepository(to);
    final saved = await library.watchLibrary(MediaType.manga).first;
    expect(saved.single.name, 'A');
    final progress = await library.watchProgress(_key).first;
    expect(progress['/a/1']!.position, 4);

    final all = await CategoryRepository(to).watchAll().first;
    expect(all.map((c) => c.name), ['Other', 'cosy']);
    final members = await CategoryRepository(to).watchMembers().first;
    expect(members[all.last.id], {(sourceId: 's', entryId: '/a')});

    final preferences = await loadPreferences(to);
    expect(preferences.get(Settings.pureBlack), isTrue);
    expect(preferences.get(Settings.appLock), isFalse);
    final home = (await to.select(to.preferences).get()).singleWhere(
      (row) => row.key == Settings.homeParts.key,
    );
    expect(home.value, 'list-${all.last.id},-saved');
    expect(await LibraryRepository(to).watchBookmarks(_key).first, {'/a/1'});
  });

  test('never moves back what is further along here', () async {
    await read(from, 2);
    // Times are kept in whole seconds.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await read(to, 9, completed: true);
    await move();
    final progress = await LibraryRepository(to).watchProgress(_key).first;
    expect(progress['/a/1']!.position, 9);
    expect(progress['/a/1']!.completed, isTrue);
  });

  test('refuses other files, and changes nothing with a damaged one', () async {
    final service = BackupService(to);
    for (final text in ['', '[]', '{"app":"other"}', 'PNG']) {
      expect(
        () => service.read(utf8.encode(text)),
        throwsA(isA<BackupException>()),
      );
    }
    final newer = jsonDecode(await BackupService(from).create()) as Map
      ..['format'] = 99;
    expect(
      () => service.read(utf8.encode(jsonEncode(newer))),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('newer'),
        ),
      ),
    );

    await LibraryRepository(from).setSaved(_key, _entry, true);
    final json = jsonDecode(await BackupService(from).create()) as Map;
    ((json['tables'] as Map)['links'] as List).add({'broken': true});
    await expectLater(
      service.restore(service.read(utf8.encode(jsonEncode(json)))),
      throwsA(isA<BackupException>()),
    );
    expect(
      await LibraryRepository(to).watchLibrary(MediaType.manga).first,
      isEmpty,
    );
  });

  test('a database of version 0.1 is brought up to date', () async {
    final raw = sqlite3.openInMemory();
    final old = AppDatabase(
      NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
    );
    await LibraryRepository(old).setSaved(_key, _entry, true);
    await old.close();
    raw.execute('''
      DROP TABLE category_entries;
      DROP TABLE categories;
      DROP TABLE downloads;
      PRAGMA user_version = 2;
    ''');

    final database = AppDatabase(NativeDatabase.opened(raw));
    expect(await CategoryRepository(database).create('New'), 1);
    expect(await database.select(database.downloads).get(), isEmpty);
    final saved = await LibraryRepository(database)
        .watchLibrary(MediaType.manga)
        .first;
    expect(saved, hasLength(1));
    await database.close();
  });

  test('keys and passwords stay out of it', () async {
    Future<void> install(AppDatabase database, String address, String key) =>
        database
            .into(database.extensions)
            .insertOnConflictUpdate(
              ExtensionsCompanion.insert(
                id: 'server',
                manifest: jsonEncode({
                  'id': 'server',
                  'name': 'Server',
                  'version': 1,
                  'apiVersion': 1,
                  'language': 'en',
                  'types': ['manga'],
                  'hosts': <String>[],
                  'settings': [
                    {'key': 'address', 'type': 'text', 'title': 'Address'},
                    {
                      'key': 'key',
                      'type': 'text',
                      'title': 'Key',
                      'secret': true,
                    },
                  ],
                }),
                script: '',
                repositoryUrl: '',
                settings: Value(jsonEncode({'address': address, 'key': key})),
              ),
            );
    const secret = 'pass"4711';
    await install(from, 'elsewhere', secret);
    await LibraryRepository(from).saveProgress(
      key: _key,
      entry: MediaEntry(
        id: '/a',
        type: MediaType.manga,
        title: 'A',
        cover: RemoteFile(
          Uri.parse('https://a.test/a.jpg'),
          headers: const {'X-Key': secret},
        ),
      ),
      unit: const MediaUnit(id: '/a/1', title: 'Chapter 1'),
      position: 1,
      total: 9,
      completed: false,
    );
    expect(await BackupService(from).create(), isNot(contains('4711')));

    // A file cannot send the key of this device to another address.
    await install(to, 'home', 'mine');
    await move();
    final row = await to.select(to.extensions).getSingle();
    expect(jsonDecode(row.settings), {'address': 'home', 'key': 'mine'});
  });
}
