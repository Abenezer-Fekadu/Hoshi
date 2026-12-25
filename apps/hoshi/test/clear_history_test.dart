import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/backup/backup_service.dart';
import 'package:hoshi/core/backup/kept_backups.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:source_api/source_api.dart';

TitleKey _key(MediaType type) =>
    (sourceId: 's', entryId: type.name, type: type);

void main() {
  late AppDatabase db;
  late LibraryRepository library;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    library = LibraryRepository(db);
    for (final type in MediaType.values) {
      for (final done in [true, false]) {
        await library.saveProgress(
          key: _key(type),
          entry: MediaEntry(id: type.name, type: type, title: type.name),
          unit: MediaUnit(id: '$done', title: '$done'),
          position: 3,
          total: 9,
          completed: done,
        );
      }
    }
  });

  Future<List<String>> history() async => [
    for (final item in await library.watchHistory().first) item.title.name,
  ];
  Future<Map<String, UnitProgress>> units(MediaType type) =>
      library.watchProgress(_key(type)).first;

  test('clears one kind and can be undone', () async {
    final rows = await library.clearHistory(type: MediaType.anime);
    expect(rows, hasLength(2));
    expect(await history(), ['manga']);
    expect(await units(MediaType.anime), isEmpty);
    await library.putBack(rows);
    expect(await history(), hasLength(2));
  });

  test('can keep what is finished', () async {
    final rows = await library.clearHistory(keepFinished: true);
    expect(await history(), isEmpty);
    final left = await units(MediaType.manga);
    expect(left.keys, ['true']);
    expect(left['true']!.completed, isTrue);
    await library.putBack(rows);
    expect(await history(), hasLength(2));
  });

  test('leaves what is older', () async {
    final rows = await library.clearHistory(
      since: DateTime.now().add(const Duration(minutes: 1)),
    );
    expect(rows, isEmpty);
    expect(await history(), hasLength(2));
  });

  test('a backup holds the chosen parts only', () async {
    await library.setSaved(
      _key(MediaType.manga),
      const MediaEntry(id: 'manga', type: MediaType.manga, title: 'manga'),
      true,
    );
    final service = BackupService(db);
    Future<Backup> make(Set<BackupPart> parts) async =>
        service.read(utf8.encode(await service.create(parts: parts)));
    final history = await make({BackupPart.history});
    expect(history.parts, {BackupPart.history});
    expect((history.units, history.titles), (4, 0));
    final all = await make(BackupPart.all);
    expect(all.titles, 1);
    expect(all.only({BackupPart.library}).units, 0);
  });

  test('backups are made when due, and old ones go', () async {
    final folder = await Directory.systemTemp.createTemp('hoshi_backups');
    addTearDown(() => folder.delete(recursive: true));
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        backupFolderProvider.overrideWithValue(() async => folder),
      ],
    );
    addTearDown(container.dispose);
    final kept = container.read(keptBackupsProvider.notifier);
    Future<int> count() async =>
        (await container.read(keptBackupsProvider.future)).length;

    await kept.makeIfDue();
    await kept.makeIfDue();
    expect(await count(), 1);
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.autoBackup, AutoBackup.off);
    for (var i = 0; i < 6; i++) {
      await kept.make(beforeRestore: i == 5);
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(await count(), KeptBackups.most);
    final newest = (await container.read(keptBackupsProvider.future)).first;
    expect(newest.beforeRestore, isTrue);
    expect(BackupService(db).read(await kept.read(newest)).units, 4);
  });
}
