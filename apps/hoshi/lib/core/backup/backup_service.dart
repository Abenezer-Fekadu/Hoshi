import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../home_sections.dart';
import '../preferences/preferences.dart';
import '../providers.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(databaseProvider)),
);

/// What can be backed up and restored on its own.
enum BackupPart {
  library('Saved titles and lists', {
    'bookmarks',
    'links',
    'categories',
    'categoryEntries',
    'favourites',
    'notes',
    'listedTitles',
  }),
  history('History and progress', {'progress'}),
  extensions('Extensions', {'repositories', 'extensions'}),
  settings('Settings', {'preferences'});

  const BackupPart(this.label, this.tables);

  final String label;

  /// Titles are beside these, because two of the parts need them.
  final Set<String> tables;

  static const all = {library, history, extensions, settings};
}

/// What a backup holds, for showing before it is restored.
class Backup {
  const Backup._(this.createdAt, this._tables);

  final DateTime createdAt;
  final Map<String, List<Map<String, dynamic>>> _tables;

  List<Map<String, dynamic>> _rows(String table) => _tables[table] ?? const [];

  Set<BackupPart> get parts => {
    for (final part in BackupPart.values)
      if (part.tables.any((table) => _rows(table).isNotEmpty) ||
          (part == BackupPart.library && titles > 0))
        part,
  };

  Backup only(Set<BackupPart> parts) => Backup._(createdAt, {
    if (parts.contains(BackupPart.library))
      'titles': _rows('titles')
    else if (parts.contains(BackupPart.history))
      'titles': [
        for (final title in _rows('titles')) {...title, 'savedAt': null},
      ],
    for (final part in parts)
      for (final table in part.tables) table: _rows(table),
  });

  int get titles =>
      _rows('titles').where((title) => title['savedAt'] != null).length +
      _rows('listedTitles').length;
  int get units => _rows('progress').length;
  int get extensions => _rows('extensions').length;
  int get categories => _rows('categories').length;
}

/// Writes what the app knows to a file and reads it back.
///
/// Sign-ins are left out, because they would let whoever has the file into the
/// account. Downloads are left out for their size.
class BackupService {
  const BackupService(this._db);

  static const _format = 1;

  final AppDatabase _db;

  Future<String> create({Set<BackupPart> parts = BackupPart.all}) async {
    final backup = Backup._(DateTime.now(), await _all()).only(parts);
    return jsonEncode({
      'app': 'hoshi',
      'format': _format,
      'createdAt': backup.createdAt.toIso8601String(),
      'tables': backup._tables,
    });
  }

  Future<Map<String, List<Map<String, dynamic>>>> _all() => _db.transaction(
    () async {
      Future<List<Map<String, dynamic>>>
      all<T extends Table, R extends DataClass>(TableInfo<T, R> table) async =>
          [for (final row in await _db.select(table).get()) row.toJson()];
      final preferences = [
        for (final row in await _db.select(_db.preferences).get())
          if (!Settings.ofThisDevice.contains(row.key)) row.toJson(),
      ];
      final extensions = await _db.select(_db.extensions).get();
      final secrets = [
        for (final row in extensions)
          for (final secret in _secrets(row).values)
            // As it is written inside of JSON.
            jsonEncode(secret).substring(1, jsonEncode(secret).length - 1),
      ];
      return {
        'repositories': await all(_db.repositories),
        'extensions': [
          for (final row in extensions)
            row.copyWith(settings: _without(row, _secrets(row))).toJson(),
        ],
        'titles': [
          for (final row in await _db.select(_db.titles).get())
            // Covers may only load with the key of their extension.
            (secrets.any(row.coverHeaders.contains)
                    ? row.copyWith(coverHeaders: '{}')
                    : row)
                .toJson(),
        ],
        'progress': await all(_db.progress),
        'links': await all(_db.links),
        'bookmarks': await all(_db.bookmarks),
        'categories': await all(_db.categories),
        'categoryEntries': await all(_db.categoryEntries),
        'favourites': await all(_db.favourites),
        'notes': await all(_db.notes),
        'listedTitles': await all(_db.listedTitles),
        'preferences': preferences,
      };
    },
  );

  Backup read(List<int> bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map;
      if (json['app'] != 'hoshi') throw const FormatException();
      if (json['format'] as int > _format) {
        throw const BackupException(
          'This backup was made by a newer version of Hoshi. Update first.',
        );
      }
      return Backup._(DateTime.parse(json['createdAt'] as String), {
        for (final MapEntry(:key, :value) in (json['tables'] as Map).entries)
          key as String: (value as List).cast<Map<String, dynamic>>(),
      });
    } on BackupException {
      rethrow;
    } on Object {
      throw const BackupException('This file is not a Hoshi backup.');
    }
  }

  /// Adds the backup to what is here. Where both know something, the one that
  /// is further along is kept. Either all of it is restored or nothing.
  Future<void> restore(Backup backup) async {
    try {
      await _db.transaction(() => _restore(backup));
    } on Object catch (error) {
      if (error is BackupException) rethrow;
      throw const BackupException(
        'This backup is damaged. Nothing was changed.',
      );
    }
  }

  Future<void> _restore(Backup backup) async {
    for (final json in backup._rows('repositories')) {
      await _db
          .into(_db.repositories)
          .insertOnConflictUpdate(Repository.fromJson(json));
    }

    final installed = {
      for (final row in await _db.select(_db.extensions).get()) row.id: row,
    };
    for (final json in backup._rows('extensions')) {
      final row = Extension.fromJson(json);
      final here = installed[row.id];
      // One that holds a key stays as it is. The backup has no key, and a file
      // must not decide where the key of this device is sent.
      if (here == null ||
          _secrets(here).isEmpty && _version(row) >= _version(here)) {
        await _db.into(_db.extensions).insertOnConflictUpdate(row);
      }
    }

    for (final json in backup._rows('titles')) {
      final row = SavedTitle.fromJson(json);
      await _db
          .into(_db.titles)
          .insert(
            row,
            onConflict: row.savedAt == null
                ? DoNothing()
                : DoUpdate<$TitlesTable, SavedTitle>(
                    (_) => TitlesCompanion(savedAt: Value(row.savedAt)),
                    where: (old) => old.savedAt.isNull(),
                  ),
          );
    }

    for (final json in backup._rows('progress')) {
      final row = UnitProgress.fromJson(json);
      await _db
          .into(_db.progress)
          .insert(
            row,
            onConflict: DoUpdate<$ProgressTable, UnitProgress>(
              (_) => row.toCompanion(false),
              where: (old) => old.updatedAt.isSmallerThanValue(row.updatedAt),
            ),
          );
    }

    for (final json in backup._rows('links')) {
      await _db
          .into(_db.links)
          .insert(TitleLink.fromJson(json), mode: InsertMode.insertOrIgnore);
    }

    for (final json in backup._rows('bookmarks')) {
      await _db
          .into(_db.bookmarks)
          .insert(Bookmark.fromJson(json), mode: InsertMode.insertOrIgnore);
    }

    for (final json in backup._rows('favourites')) {
      final row = SavedFavourite.fromJson(json);
      if (row.state == FavouriteState.removing) continue;
      await _db
          .into(_db.favourites)
          .insert(
            // Whether the service has it is found out here anew.
            row.copyWith(state: FavouriteState.here),
            mode: InsertMode.insertOrIgnore,
          );
    }

    for (final json in backup._rows('notes')) {
      final row = TitleNote.fromJson(json);
      await _db
          .into(_db.notes)
          .insert(
            row,
            onConflict: DoUpdate<$NotesTable, TitleNote>(
              (_) => row.toCompanion(false),
              where: (old) => old.updatedAt.isSmallerThanValue(row.updatedAt),
            ),
          );
    }

    for (final json in backup._rows('listedTitles')) {
      final row = ListedTitle.fromJson(json);
      await _db
          .into(_db.listedTitles)
          .insert(
            row,
            onConflict: DoUpdate<$ListedTitlesTable, ListedTitle>(
              (_) => row.toCompanion(false),
              where: (old) => old.updatedAt.isSmallerThanValue(row.updatedAt),
            ),
          );
    }

    // Numbers of categories differ between devices, names do not.
    final known = {
      for (final row in await _db.select(_db.categories).get())
        row.name.toLowerCase(): row.id,
    };
    final ids = <int, int>{};
    for (final json in backup._rows('categories')) {
      final row = Category.fromJson(json);
      ids[row.id] = known[row.name.toLowerCase()] ??= await _db
          .into(_db.categories)
          .insert(
            CategoriesCompanion.insert(
              name: row.name,
              position: known.length + row.position,
            ),
          );
    }
    for (final json in backup._rows('categoryEntries')) {
      final row = CategoryEntry.fromJson(json);
      final id = ids[row.categoryId];
      if (id == null) continue;
      await _db
          .into(_db.categoryEntries)
          .insertOnConflictUpdate(row.copyWith(categoryId: id));
    }

    for (final json in backup._rows('preferences')) {
      final row = Preference.fromJson(json);
      if (Settings.ofThisDevice.contains(row.key)) continue;
      await _db
          .into(_db.preferences)
          .insertOnConflictUpdate(
            row.key != Settings.homeParts.key
                ? row
                : row.copyWith(value: _renumbered(row.value, ids)),
          );
    }
  }

  /// The parts of Home with the numbers that the lists have here.
  static String _renumbered(String parts, Map<int, int> ids) =>
      parts.replaceAllMapped(
        RegExp('${HomeSection.ownPrefix}(\\d+)'),
        (match) => '${HomeSection.ownPrefix}${ids[int.parse(match[1]!)] ?? 0}',
      );

  /// Also refuses an extension that this version of the app cannot run.
  static int _version(Extension row) {
    final manifest = SourceManifest.fromJson(jsonDecode(row.manifest));
    return manifest.isSupported ? manifest.version : -1;
  }

  /// The keys and passwords among the settings of an extension.
  static Map<String, String> _secrets(Extension row) {
    final manifest = SourceManifest.fromJson(jsonDecode(row.manifest));
    final settings = jsonDecode(row.settings) as Map;
    return {
      for (final setting in manifest.settings)
        if (setting.isSecret)
          if (settings[setting.key] case final String value
              when value.isNotEmpty)
            setting.key: value,
    };
  }

  static String _without(Extension row, Map<String, String> secrets) =>
      jsonEncode({
        for (final MapEntry(:key, :value)
            in (jsonDecode(row.settings) as Map).entries)
          if (!secrets.containsKey(key)) key: value,
      });
}
