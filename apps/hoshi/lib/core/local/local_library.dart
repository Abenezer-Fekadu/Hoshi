import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../tracking/catalogue_providers.dart';
import 'file_index.dart';
import 'folders.dart';
import 'local_source.dart' show localSourceId;
import 'original_covers.dart';
import 'unpacker.dart';

/// Where the index and the covers are kept, and where chapters are unpacked.
final localFoldersProvider =
    Provider<
      ({
        Future<Directory> Function() kept,
        Future<Directory> Function() passing,
      })
    >(
      (ref) => (
        kept: () async =>
            Directory('${(await getApplicationSupportDirectory()).path}/local'),
        passing: () async => Directory(
          '${(await getApplicationCacheDirectory()).path}/local_pages',
        ),
      ),
    );

final unpackerProvider = Provider<Unpacker>(
  (ref) => Unpacker(
    ref.watch(localFoldersProvider).passing,
    keep: () =>
        ref.read(preferencesProvider).get(Settings.unpackedChapters).round(),
  ),
);

/// The manga in the folders that the person chose.
class LocalLibrary {
  const LocalLibrary({
    this.folders = const [],
    this.titles = const [],
    this.covers = const {},
    this.originals = const {},
    this.revision = 0,
    this.scanning = false,
    this.problem,
  });

  final List<String> folders;
  final List<LocalManga> titles;

  /// Pictures, by the name of the manga.
  final Map<String, RemoteFile> covers;

  /// The covers they were published with, from the catalogue.
  final Map<String, RemoteFile> originals;

  /// A picture that the person put into the folder goes before anything else.
  RemoteFile? coverOf(LocalManga manga) =>
      (manga.cover == null ? originals[manga.name] : null) ??
      covers[manga.name];

  /// Goes up when pages about these titles should be built again.
  final int revision;
  final bool scanning;

  /// Why the last look at the folders did not work.
  final String? problem;

  LocalManga? find(String name) =>
      titles.where((manga) => manga.name == name).firstOrNull;

  LocalLibrary _with({
    List<String>? folders,
    List<LocalManga>? titles,
    Map<String, RemoteFile>? covers,
    Map<String, RemoteFile>? originals,
    int? revision,
    bool? scanning,
    String? problem,
  }) => LocalLibrary(
    folders: folders ?? this.folders,
    titles: titles ?? this.titles,
    covers: covers ?? this.covers,
    originals: originals ?? this.originals,
    revision: revision ?? this.revision,
    scanning: scanning ?? this.scanning,
    problem: problem,
  );
}

final originalCoversProvider = Provider<OriginalCovers>(
  (ref) => OriginalCovers(
    () async => Directory(
      '${(await ref.read(localFoldersProvider).kept()).path}/originals',
    ),
    ref.watch(catalogueProvider),
    ref.watch(httpClientProvider),
    Future<void>.delayed,
  ),
);

final localLibraryProvider =
    AsyncNotifierProvider<LocalLibraryNotifier, LocalLibrary>(
      LocalLibraryNotifier.new,
    );

/// Remembers what was found, so that it is there when the app opens, and then
/// looks whether something changed.
class LocalLibraryNotifier extends AsyncNotifier<LocalLibrary> {
  static const _format = 1;

  Future<void>? _scan;
  var _again = false;

  Folders get _folders => ref.read(foldersProvider);

  @override
  Future<LocalLibrary> build() async {
    final fixed = await _folders.fixed;
    final folders = fixed != null
        ? [fixed]
        : ref
              .read(preferencesProvider)
              .get(Settings.mangaFolders)
              .split('\n')
              .where((folder) => folder.isNotEmpty)
              .toList();
    if (folders.isEmpty) return const LocalLibrary();
    final titles = await _read();
    final library = LocalLibrary(
      folders: folders,
      titles: titles,
      covers: await _coversOf(titles),
      originals: await _originalsOf(titles),
      scanning: true,
    );
    ref.listen(
      preferencesProvider.select((p) => p.get(Settings.catalogueCovers)),
      (_, _) => _findOriginals().ignore(),
    );
    Timer.run(() {
      if (ref.mounted) scan().ignore();
    });
    return library;
  }

  // Folders

  /// Returns false when the person changed their mind.
  Future<bool> addFolder() async {
    final folder = await _folders.pick();
    if (folder == null) return false;
    final library = await future;
    if (!library.folders.contains(folder)) {
      await _setFolders([...library.folders, folder]);
    }
    await scan();
    return true;
  }

  Future<void> removeFolder(String folder) async {
    final library = await future;
    await _setFolders([
      for (final other in library.folders)
        if (other != folder) other,
    ]);
    await _folders.forget(folder);
    await scan();
  }

  Future<void> _setFolders(List<String> folders) async {
    await ref
        .read(preferencesProvider.notifier)
        .set(Settings.mangaFolders, folders.join('\n'));
    state = AsyncData((await future)._with(folders: folders));
  }

  // Looking for files

  /// Finds what was added, changed or removed. Asked for while it is at it, it
  /// looks once more, since the folders may be others by now.
  Future<void> scan() {
    _again = true;
    return _scan ??= _scanAll().whenComplete(() => _scan = null);
  }

  Future<void> _scanAll() async {
    while (_again) {
      _again = false;
      final before = await future;
      if (!ref.mounted) return;
      state = AsyncData(before._with(scanning: true));
      final titles = <String, LocalManga>{};
      String? problem;
      for (final folder in before.folders) {
        try {
          final files = await _folders.list(folder);
          final found = await compute(_index, (files, _folders.nameOf(folder)));
          for (final manga in found) {
            titles.update(
              manga.name,
              (other) => _joined(other, manga),
              ifAbsent: () => manga,
            );
          }
        } on SourceException catch (error) {
          problem = error.message;
        }
      }
      if (!ref.mounted) return;
      // A card that is not in the phone should not empty the library.
      final all = problem != null && titles.isEmpty
          ? before.titles
          : titles.values.toList();
      final json = _encode(all);
      final changed = json != _encode(before.titles);
      final now = state.requireValue;
      state = AsyncData(
        now._with(
          titles: all,
          covers: await _coversOf(all),
          originals: await _originalsOf(all),
          revision: now.revision + (changed ? 1 : 0),
          scanning: false,
          problem: problem,
        ),
      );
      if (changed) await _write(json);
      if (!_again) await _findCovers();
    }
    // Takes long for many titles, and nobody has to wait for it.
    if (ref.mounted) _findOriginals().ignore();
  }

  static LocalManga _joined(LocalManga a, LocalManga b) {
    final known = {for (final unit in a.units) unit.id};
    return LocalManga(a.name, [
      ...a.units,
      for (final unit in b.units)
        if (!known.contains(unit.id)) unit,
    ], cover: a.cover ?? b.cover);
  }

  // The index

  static String _encode(List<LocalManga> titles) => jsonEncode({
    'format': _format,
    'titles': [for (final manga in titles) manga.toJson()],
  });

  Future<File> _file(String name) async =>
      File('${(await ref.read(localFoldersProvider).kept()).path}/$name');

  Future<List<LocalManga>> _read() async {
    try {
      final file = await _file('index.json');
      if (!await file.exists()) return const [];
      final json = jsonDecode(await file.readAsString()) as Map;
      if (json['format'] != _format) return const [];
      return [
        for (final manga in json['titles'] as List)
          LocalManga.fromJson((manga as Map).cast()),
      ];
    } on Object catch (error) {
      // It is made again right away.
      debugPrint('The index could not be read: $error');
      return const [];
    }
  }

  Future<void> _write(String json) async {
    try {
      final file = await _file('index.json');
      await file.parent.create(recursive: true);
      await file.writeAsString(json, flush: true);
    } on FileSystemException catch (error) {
      debugPrint('The index could not be stored: $error');
    }
  }

  // Covers

  Future<String> _coverPath(LocalManga manga) async {
    final from = manga.cover == null
        ? manga.units.first.version
        : '${manga.cover!.path} ${manga.cover!.size} ${manga.cover!.modified}';
    final name = '${sha1.convert(utf8.encode(from))}';
    return (await _file('covers/$name')).path;
  }

  Future<Map<String, RemoteFile>> _coversOf(List<LocalManga> titles) async => {
    for (final manga in titles)
      if (await _coverPath(manga) case final path
          when await File(path).exists())
        manga.name: RemoteFile(Uri.file(path)),
  };

  Future<void> _findCovers() async {
    final library = state.requireValue;
    final missing = {
      for (final manga in library.titles)
        if (!library.covers.containsKey(manga.name))
          await _coverPath(manga): manga,
    };
    if (missing.isNotEmpty) {
      await Directory((await _file('covers')).path).create(recursive: true);
      final found = <String, RemoteFile>{};
      void show({required bool done}) {
        final now = state.requireValue;
        state = AsyncData(
          now._with(
            covers: {...now.covers, ...found},
            revision: now.revision + (done && found.isNotEmpty ? 1 : 0),
            problem: now.problem,
          ),
        );
      }

      final sinceShown = Stopwatch()..start();
      await for (final path in Unpacker.covers(missing)) {
        if (!ref.mounted) return;
        found[missing[path]!.name] = RemoteFile(Uri.file(path));
        if (sinceShown.elapsedMilliseconds < 800) continue;
        sinceShown.reset();
        show(done: false);
      }
      if (!ref.mounted) return;
      show(done: true);
    }
    await _forgetOldCovers();
  }

  bool get _wantsOriginals =>
      ref.read(preferencesProvider).get(Settings.catalogueCovers);

  /// Which title of the catalogue each manga is, where the person said so.
  Future<Map<String, int>> _links() async {
    final database = ref.read(databaseProvider);
    final rows = await (database.select(
      database.links,
    )..where((t) => t.sourceId.equals(localSourceId))).get();
    return {for (final row in rows) row.entryId: row.anilistId};
  }

  Future<Map<String, RemoteFile>> _originalsOf(List<LocalManga> titles) async =>
      _wantsOriginals && titles.isNotEmpty
      ? ref
            .read(originalCoversProvider)
            .kept(titles.map((manga) => manga.name), await _links())
      : const {};

  Future<void>? _looking;
  var _lookAgain = false;

  /// Also call this after a manga was linked to the catalogue.
  Future<void> lookForCovers() => _findOriginals();

  Future<void> _findOriginals() {
    _lookAgain = true;
    return _looking ??= _lookUp().whenComplete(() => _looking = null);
  }

  Future<void> _lookUp() async {
    while (_lookAgain && ref.mounted) {
      _lookAgain = false;
      final titles = (await future).titles;
      final links = await _links();
      final kept = await _originalsOf(titles);
      if (!ref.mounted) return;
      await _showOriginals(kept);
      if (!_wantsOriginals) continue;
      final found = {...kept};
      final search = ref.read(originalCoversProvider).find([
        for (final manga in titles)
          if (manga.cover == null) manga.name,
      ], links);
      await for (final (name, cover) in search) {
        if (!ref.mounted || !_wantsOriginals) return;
        found[name] = cover;
        await _showOriginals({...found});
        if (_lookAgain) break;
      }
    }
  }

  Future<void> _showOriginals(Map<String, RemoteFile> originals) async {
    final now = state.requireValue;
    if (mapEquals(
      now.originals.map((name, cover) => MapEntry(name, cover.url)),
      originals.map((name, cover) => MapEntry(name, cover.url)),
    )) {
      return;
    }
    final next = now._with(
      originals: originals,
      revision: now.revision + 1,
      problem: now.problem,
    );
    state = AsyncData(next);
    // Home and the history show what they stored.
    final database = ref.read(databaseProvider);
    await database.batch((batch) {
      for (final manga in next.titles) {
        batch.update(
          database.titles,
          TitlesCompanion(coverUrl: Value(next.coverOf(manga)?.url.toString())),
          where: (t) =>
              t.sourceId.equals(localSourceId) & t.entryId.equals(manga.name),
        );
      }
    });
  }

  Future<void> _forgetOldCovers() async {
    final used = {
      for (final cover in state.requireValue.covers.values)
        cover.url.toFilePath(),
    };
    try {
      final folder = Directory((await _file('covers')).path);
      if (!await folder.exists()) return;
      await for (final file in folder.list()) {
        if (!used.contains(file.path)) await file.delete();
      }
    } on FileSystemException catch (error) {
      debugPrint('Old covers could not be removed: $error');
    }
  }
}

List<LocalManga> _index((List<FoundFile>, String) found) =>
    indexFiles(found.$1, found.$2);
