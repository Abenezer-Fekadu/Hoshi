import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../database/database.dart';
import '../local/local_library.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../tracking/title_pictures.dart';
import '../updates/updates.dart';
import '../widgets/image_store.dart';

/// What Hoshi keeps only to be quicker. All of it can go at any time.
enum CacheKind {
  covers('Covers', 'Posters, banners and portraits'),
  pages('Pages', 'Of chapters you read without downloading them'),
  unpacked('Unpacked chapters', 'From your own CBZ, ZIP and other files'),
  facts('Facts about episodes', 'Which ones are filler or a recap'),
  updates('Updates of Hoshi', 'Installers that were downloaded'),
  web('Web pages', 'What pages you opened inside Hoshi left here');

  const CacheKind(this.label, this.note);

  final String label;
  final String note;
}

@immutable
class CacheUse {
  const CacheUse(this.bytes, this.count, [this.oldest]);

  static const none = CacheUse(0, 0);

  final int bytes;
  final int count;

  /// When something in it was looked at last, longest ago.
  final DateTime? oldest;
}

/// Where the system lets apps put what may disappear. Replaced in tests.
final temporaryFolderProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

final cachesProvider = Provider<Caches>(Caches.new);

/// How much of each there is. Asked anew after something was cleared.
final cacheUseProvider = FutureProvider.autoDispose<Map<CacheKind, CacheUse>>(
  (ref) => ref.watch(cachesProvider).measure(),
);

class Caches {
  Caches(this._ref);

  final Ref _ref;
  Future<void>? _trimming;

  static final _stores = {
    CacheKind.covers: (coverStore, Settings.coverRoom),
    CacheKind.pages: (pageStore, Settings.pageRoom),
  };

  AppDatabase get _db => _ref.read(databaseProvider);

  Future<Directory> _folder(CacheKind kind) async {
    final root = (await _ref.read(temporaryFolderProvider)()).path;
    return switch (kind) {
      CacheKind.unpacked => await _ref.read(localFoldersProvider).passing(),
      // Where Android puts it.
      CacheKind.web => Directory('$root/WebView'),
      CacheKind.updates => await _ref.read(updatesFolderProvider)(),
      _ => Directory('$root/${kind.name}'),
    };
  }

  Expression<bool> _facts($PreferencesTable t) =>
      t.key.like('${playerKeyPrefix}kinds:%') |
      t.key.like('${PictureFinder.keyPrefix}%');

  Future<Map<CacheKind, CacheUse>> measure() async {
    final folders = <String>[];
    final kinds = [
      for (final kind in CacheKind.values)
        if (kind != CacheKind.facts) kind,
    ];
    for (final kind in kinds) {
      folders.add((await _folder(kind)).path);
    }
    // Asking about thousands of files takes a moment.
    final found = await Isolate.run(
      () => [for (final folder in folders) _measure(folder)],
    );
    final facts = await (_db.select(_db.preferences)..where(_facts)).get();
    return {
      for (final (index, kind) in kinds.indexed) kind: found[index],
      CacheKind.facts: CacheUse(
        facts.fold(0, (sum, row) => sum + row.key.length + row.value.length),
        facts.length,
      ),
    };
  }

  static CacheUse _measure(String path) {
    final folder = Directory(path);
    var bytes = 0, count = 0;
    DateTime? oldest;
    try {
      if (!folder.existsSync()) return CacheUse.none;
      for (final file in folder.listSync(recursive: true)) {
        if (file is! File) continue;
        final about = file.statSync();
        if (about.size < 0) continue; // Gone in the meantime.
        bytes += about.size;
        count++;
        if (oldest == null || about.modified.isBefore(oldest)) {
          oldest = about.modified;
        }
      }
    } on FileSystemException catch (error) {
      debugPrint('A cache could not be measured: $error');
    }
    return CacheUse(bytes, count, oldest);
  }

  Future<void> clear(CacheKind kind) async {
    switch (kind) {
      case CacheKind.covers || CacheKind.pages:
        PaintingBinding.instance.imageCache.clear();
        await _stores[kind]!.$1.emptyCache();
        await _sweep(await _folder(kind), _stores[kind]!.$1);
      case CacheKind.unpacked:
        await _ref.read(unpackerProvider).clear();
      case CacheKind.facts:
        await (_db.delete(_db.preferences)..where(_facts)).go();
      case CacheKind.updates:
        await _ref.read(installProvider.notifier).remove();
      case CacheKind.web:
        // Cookies stay, or people would be signed out everywhere.
        if (WebViewPlatform.instance != null) {
          await WebViewController().clearCache();
        }
    }
  }

  /// The pictures from the sites that [isFrom] says yes to.
  Future<Map<CacheKind, List<CacheObject>>> _from(
    bool Function(Uri address) isFrom,
  ) async => {
    for (final MapEntry(key: kind, value: (store, _)) in _stores.entries)
      kind: [
        for (final object in await _objects(store))
          if (Uri.tryParse(object.url) case final address? when isFrom(address))
            object,
      ],
  };

  Future<CacheUse> measureFrom(bool Function(Uri address) isFrom) async {
    var bytes = 0, count = 0;
    for (final MapEntry(key: kind, value: objects) in (await _from(
      isFrom,
    )).entries) {
      final folder = (await _folder(kind)).path;
      for (final object in objects) {
        final size = (await File('$folder/${object.relativePath}').stat()).size;
        if (size < 0) continue;
        bytes += size;
        count++;
      }
    }
    return CacheUse(bytes, count);
  }

  Future<void> clearFrom(bool Function(Uri address) isFrom) async {
    PaintingBinding.instance.imageCache.clear();
    for (final MapEntry(key: kind, value: objects) in (await _from(
      isFrom,
    )).entries) {
      for (final object in objects) {
        await _stores[kind]!.$1.store.removeCachedFile(object);
      }
    }
  }

  static final _open = <CacheManager, Future<bool>>{};

  static Future<List<CacheObject>> _objects(CacheManager store) async {
    // The store itself only opens this once a picture is asked for. It counts
    // who did, and like the store this never closes it.
    await (_open[store] ??= store.config.repo.open());
    return store.config.repo.getAllObjects();
  }

  /// Files that nothing knows of any more, left when the app was closed at the
  /// wrong moment.
  Future<void> _sweep(Directory folder, CacheManager store) async {
    if (!await folder.exists()) return;
    final known = {
      for (final object in await _objects(store)) object.relativePath,
    };
    final edge = DateTime.now().subtract(const Duration(minutes: 1));
    await for (final file in folder.list()) {
      if (file is! File || known.contains(file.uri.pathSegments.last)) continue;
      // One that is just arriving is not known yet.
      if ((await file.stat()).modified.isBefore(edge)) await file.delete();
    }
  }

  /// Keeps to the limits. What was looked at longest ago goes first.
  Future<void> trim() =>
      _trimming ??= _trim().whenComplete(() => _trimming = null);

  Future<void> _trim() async {
    final preferences = _ref.read(preferencesProvider);
    for (final MapEntry(key: kind, value: (store, room)) in _stores.entries) {
      final limit = preferences.get(room) * (1 << 20);
      final days = preferences.get(Settings.cacheDays).round();
      if (limit == 0 && days == 0) continue;
      final folder = await _folder(kind);
      final objects = await _objects(store);
      final sizes = <CacheObject, int>{};
      for (final object in objects) {
        final about = await File('${folder.path}/${object.relativePath}')
            .stat();
        sizes[object] = about.size < 0 ? 0 : about.size;
      }
      for (final object in leaving(
        sizes,
        limit: limit == 0 ? null : limit.round(),
        since: days == 0 ? null : DateTime.now().subtract(Duration(days: days)),
      )) {
        await store.store.removeCachedFile(object);
      }
    }
  }

  /// Which of [sizes] have to go. Makes a little more room than asked for, or
  /// the next picture would begin all over.
  @visibleForTesting
  static List<CacheObject> leaving(
    Map<CacheObject, int> sizes, {
    int? limit,
    DateTime? since,
  }) {
    final never = DateTime(0);
    final byAge = sizes.keys.toList()
      ..sort((a, b) => (a.touched ?? never).compareTo(b.touched ?? never));
    var left = sizes.values.fold(0, (sum, size) => sum + size);
    final full = limit != null && left > limit;
    return [
      for (final object in byAge)
        if ((since != null && (object.touched ?? never).isBefore(since)) ||
            (full && left > limit * .9))
          () {
            left -= sizes[object]!;
            return object;
          }(),
    ];
  }
}
