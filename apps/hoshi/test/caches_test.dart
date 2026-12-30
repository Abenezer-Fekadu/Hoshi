import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/cache/caches.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/local/local_library.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/updates/updates.dart';

void main() {
  CacheObject object(String name, int daysAgo) => CacheObject(
    'https://img.example/$name',
    relativePath: name,
    validTill: DateTime(2030),
    touched: DateTime(2026, 6, 30).subtract(Duration(days: daysAgo)),
  );

  test('lets go of what was seen longest ago', () {
    final sizes = {
      object('new', 0): 40,
      object('old', 9): 30,
      object('older', 20): 30,
    };
    List<String> leaving({int? limit, DateTime? since}) => [
      for (final object in Caches.leaving(sizes, limit: limit, since: since))
        object.relativePath,
    ];
    expect(leaving(limit: 100), isEmpty);
    expect(leaving(limit: 80), ['older']);
    expect(leaving(limit: 50), ['older', 'old']);
    expect(leaving(since: DateTime(2026, 6, 15)), ['older']);
    // What went for its age counts as room.
    expect(leaving(limit: 80, since: DateTime(2026, 6, 15)), ['older']);
  });

  test('counts, and clears only what it should', () async {
    final root = await Directory.systemTemp.createTemp('caches');
    addTearDown(() => root.delete(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        temporaryFolderProvider.overrideWithValue(() async => root),
        updatesFolderProvider.overrideWithValue(
          () async => Directory('${root.path}/updates'),
        ),
        localFoldersProvider.overrideWithValue((
          kept: () async => Directory('${root.path}/kept'),
          passing: () async => Directory('${root.path}/unpacked'),
        )),
      ],
    );
    addTearDown(container.dispose);
    Future<void> file(String path, int size) async {
      final file = File('${root.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(List.filled(size, 0));
    }

    await file('updates/hoshi.apk', 100);
    await file('unpacked/one/1.jpg', 10);
    await file('unpacked/one/2.jpg', 10);
    for (final key in ['lumen:kinds:5', 'lumen:position:5', 'theme']) {
      await db
          .into(db.preferences)
          .insert(PreferencesCompanion.insert(key: key, value: 'x'));
    }

    final caches = container.read(cachesProvider);
    var use = await caches.measure();
    expect(use[CacheKind.updates]!.bytes, 100);
    expect(use[CacheKind.unpacked]!.count, 2);
    expect(use[CacheKind.facts]!.count, 1);
    expect(use[CacheKind.covers]!.bytes, 0);

    for (final kind in [
      CacheKind.updates,
      CacheKind.unpacked,
      CacheKind.facts,
    ]) {
      await caches.clear(kind);
    }
    use = await caches.measure();
    expect(use.values.every((one) => one.count == 0), isTrue);
    // Where somebody was in an episode is no cache.
    expect([
      for (final row in await db.select(db.preferences).get()) row.key,
    ], unorderedEquals(['lumen:position:5', 'theme']));
  });
}
