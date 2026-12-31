import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import 'database/database.dart';
import 'preferences/preferences.dart';
import 'providers.dart';
import 'sources/source_providers.dart';
import 'tracking/progress_sync.dart';

extension SavedTitleX on SavedTitle {
  TitleKey get key => (sourceId: sourceId, entryId: entryId, type: type);

  RemoteFile? get cover => coverUrl == null
      ? null
      : RemoteFile(
          Uri.parse(coverUrl!),
          headers: (jsonDecode(coverHeaders) as Map).cast<String, String>(),
        );
}

/// The most recent episode or chapter opened for one title.
class HistoryItem {
  const HistoryItem(this.title, this.progress, {this.catalogId});

  final SavedTitle title;
  final UnitProgress progress;

  /// The title's number in the catalogue, when it is linked to one.
  final int? catalogId;
}

final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(
    ref.watch(databaseProvider),
    isPrivate: (key) => ref.read(preferencesProvider).isPrivate(key.sourceId),
    onFinished: (key, unit) =>
        ref.read(progressSyncProvider).finished(key, unit),
  ),
);

final libraryProvider = StreamProvider.family<List<SavedTitle>, MediaType>(
  (ref, type) => ref.watch(libraryRepositoryProvider).watchLibrary(type),
);

final historyProvider = StreamProvider<List<HistoryItem>>(
  (ref) => ref.watch(libraryRepositoryProvider).watchHistory(),
);

final savedTitleProvider = StreamProvider.autoDispose
    .family<SavedTitle?, TitleKey>(
      (ref, key) => ref.watch(libraryRepositoryProvider).watchTitle(key),
    );

/// Progress of every unit of a title, by unit id.
final progressProvider = StreamProvider.autoDispose
    .family<Map<String, UnitProgress>, TitleKey>(
      (ref, key) => ref.watch(libraryRepositoryProvider).watchProgress(key),
    );

/// The bookmarked units of a title, by id.
final bookmarksProvider = StreamProvider.autoDispose
    .family<Set<String>, TitleKey>(
      (ref, key) => ref.watch(libraryRepositoryProvider).watchBookmarks(key),
    );

/// The person's library, history and reading position.
class LibraryRepository {
  LibraryRepository(this._db, {this.onFinished, this.isPrivate});

  final AppDatabase _db;

  /// Called the first time an episode or chapter is finished.
  final void Function(TitleKey key, MediaUnit unit)? onFinished;

  /// Whether nothing is to be remembered of a title right now.
  final bool Function(TitleKey key)? isPrivate;

  Stream<List<SavedTitle>> watchLibrary(MediaType type) =>
      (_db.select(_db.titles)
            ..where((t) => t.savedAt.isNotNull() & t.type.equalsValue(type))
            ..orderBy([(t) => OrderingTerm.desc(t.savedAt)]))
          .watch();

  Stream<SavedTitle?> watchTitle(TitleKey key) => (_db.select(
    _db.titles,
  )..where((t) => _isTitle(t, key))).watchSingleOrNull();

  Stream<Map<String, UnitProgress>> watchProgress(TitleKey key) =>
      (_db.select(_db.progress)..where((t) => _isProgressOf(t, key)))
          .watch()
          .map((rows) => {for (final row in rows) row.unitId: row});

  Stream<List<HistoryItem>> watchHistory() {
    final query =
        _db.select(_db.progress).join([
            innerJoin(
              _db.titles,
              _db.titles.sourceId.equalsExp(_db.progress.sourceId) &
                  _db.titles.entryId.equalsExp(_db.progress.entryId),
            ),
            leftOuterJoin(
              _db.links,
              _db.links.sourceId.equalsExp(_db.progress.sourceId) &
                  _db.links.entryId.equalsExp(_db.progress.entryId),
            ),
          ])
          ..where(_db.progress.updatedAt.isBiggerThanValue(_longAgo))
          ..orderBy([OrderingTerm.desc(_db.progress.updatedAt)]);
    return query.watch().map((rows) {
      final latest = <(String, String), HistoryItem>{};
      for (final row in rows) {
        final title = row.readTable(_db.titles);
        latest.putIfAbsent(
          (title.sourceId, title.entryId),
          () => HistoryItem(
            title,
            row.readTable(_db.progress),
            catalogId: row.readTableOrNull(_db.links)?.anilistId,
          ),
        );
      }
      return latest.values.toList();
    });
  }

  Future<void> setSaved(TitleKey key, MediaEntry entry, bool saved) =>
      _db.transaction(() async {
        await remember(key, entry);
        await (_db.update(_db.titles)..where((t) => _isTitle(t, key))).write(
          TitlesCompanion(savedAt: Value(saved ? DateTime.now() : null)),
        );
      });

  /// Stores the title and cover, leaving its place in the library alone. A
  /// cover that is known already stays when [entry] has none.
  Future<void> remember(TitleKey key, MediaEntry entry) => _db
      .into(_db.titles)
      .insertOnConflictUpdate(
        TitlesCompanion.insert(
          sourceId: key.sourceId,
          entryId: key.entryId,
          type: key.type,
          name: entry.title,
          coverUrl: Value.absentIfNull(entry.cover?.url.toString()),
          coverHeaders: entry.cover == null
              ? const Value.absent()
              : Value(jsonEncode(entry.cover!.headers)),
        ),
      );

  /// [completed] is sticky: going back to an earlier page of a finished
  /// chapter does not make it unread.
  ///
  /// Incognito mode ignores this, unless the person [asked] for it.
  Future<void> saveProgress({
    required TitleKey key,
    required MediaEntry entry,
    required MediaUnit unit,
    required int position,
    required int total,
    required bool completed,
    bool asked = false,
  }) async {
    if (!asked && (isPrivate?.call(key) ?? false)) return;
    final first = await _db.transaction(() async {
      await remember(key, entry);
      final previous =
          await (_db.select(
                _db.progress,
              )..where((t) => _isProgressOf(t, key) & t.unitId.equals(unit.id)))
              .getSingleOrNull();
      await _db
          .into(_db.progress)
          .insertOnConflictUpdate(
            ProgressCompanion.insert(
              sourceId: key.sourceId,
              entryId: key.entryId,
              unitId: unit.id,
              unitTitle: unit.title,
              position: position,
              total: total,
              completed: completed || (previous?.completed ?? false),
              updatedAt: DateTime.now(),
            ),
          );
      return completed && !(previous?.completed ?? false);
    });
    if (first) onFinished?.call(key, unit);
  }

  /// Marks many at once. The last one is what the person's list is told.
  Future<void> finishAll(
    TitleKey key,
    MediaEntry entry,
    List<MediaUnit> units,
  ) async {
    if (units.isEmpty) return;
    final now = DateTime.now();
    await _db.transaction(() async {
      await remember(key, entry);
      await _db.batch((batch) {
        for (final (index, unit) in units.indexed) {
          batch.insert(
            _db.progress,
            ProgressCompanion.insert(
              sourceId: key.sourceId,
              entryId: key.entryId,
              unitId: unit.id,
              unitTitle: unit.title,
              position: 0,
              total: 0,
              completed: true,
              // In order, so that the history shows the last one.
              updatedAt: now.subtract(Duration(seconds: units.length - index)),
            ),
            onConflict: DoUpdate<$ProgressTable, UnitProgress>(
              (_) => const ProgressCompanion(completed: Value(true)),
            ),
          );
        }
      });
    });
    final last = units.reduce(
      (a, b) => (b.number ?? 0) >= (a.number ?? 0) ? b : a,
    );
    onFinished?.call(key, last);
  }

  Stream<Set<String>> watchBookmarks(TitleKey key) =>
      (_db.select(_db.bookmarks)..where((t) => _isBookmarkOf(t, key)))
          .watch()
          .map((rows) => {for (final row in rows) row.unitId});

  Future<void> setBookmark(
    TitleKey key,
    MediaEntry entry,
    String unitId,
    bool on,
  ) async {
    if (!on) {
      await (_db.delete(
        _db.bookmarks,
      )..where((t) => _isBookmarkOf(t, key) & t.unitId.equals(unitId))).go();
      return;
    }
    await _db.transaction(() async {
      await remember(key, entry);
      await _db
          .into(_db.bookmarks)
          .insertOnConflictUpdate(
            BookmarksCompanion.insert(
              sourceId: key.sourceId,
              entryId: key.entryId,
              unitId: unitId,
              addedAt: DateTime.now(),
            ),
          );
    });
  }

  Future<void> clearUnitProgress(TitleKey key, Iterable<String> unitIds) =>
      (_db.delete(
        _db.progress,
      )..where((t) => _isProgressOf(t, key) & t.unitId.isIn(unitIds))).go();

  /// When something was finished that is not in the history any more.
  static final _longAgo = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<UnitProgress>> removeFromHistory(TitleKey key) async {
    final rows = await (_db.select(
      _db.progress,
    )..where((t) => _isProgressOf(t, key))).get();
    await _forget(rows, keepFinished: false);
    return rows;
  }

  /// Forgets what was opened [since] then, or all of it. With [keepFinished],
  /// episodes and chapters stay marked as finished, without saying when that
  /// was. Returns what [putBack] needs to undo it.
  Future<List<UnitProgress>> clearHistory({
    MediaType? type,
    DateTime? since,
    bool keepFinished = false,
  }) async {
    final query = _db.select(_db.progress).join([
      leftOuterJoin(
        _db.titles,
        _db.titles.sourceId.equalsExp(_db.progress.sourceId) &
            _db.titles.entryId.equalsExp(_db.progress.entryId),
      ),
    ]);
    if (type != null) query.where(_db.titles.type.equalsValue(type));
    if (since != null) {
      query.where(_db.progress.updatedAt.isBiggerOrEqualValue(since));
    }
    final rows = await query.map((row) => row.readTable(_db.progress)).get();
    await _forget(rows, keepFinished: keepFinished);
    return rows;
  }

  Future<void> _forget(List<UnitProgress> rows, {required bool keepFinished}) =>
      _db.batch((batch) {
        for (final row in rows) {
          if (keepFinished && row.completed) {
            batch.replace(_db.progress, row.copyWith(updatedAt: _longAgo));
          } else {
            batch.delete(_db.progress, row);
          }
        }
      });

  Future<void> putBack(List<UnitProgress> rows) =>
      _db.batch((batch) => batch.insertAllOnConflictUpdate(_db.progress, rows));

  Expression<bool> _isTitle($TitlesTable t, TitleKey key) =>
      t.sourceId.equals(key.sourceId) & t.entryId.equals(key.entryId);

  Expression<bool> _isBookmarkOf($BookmarksTable t, TitleKey key) =>
      t.sourceId.equals(key.sourceId) & t.entryId.equals(key.entryId);

  Expression<bool> _isProgressOf($ProgressTable t, TitleKey key) =>
      t.sourceId.equals(key.sourceId) & t.entryId.equals(key.entryId);
}
