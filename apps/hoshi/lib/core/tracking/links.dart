import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../providers.dart';
import '../sources/source_providers.dart';

final linkRepositoryProvider = Provider<LinkRepository>(
  (ref) => LinkRepository(ref.watch(databaseProvider)),
);

/// Where a catalogue title was found, the source chosen last first.
final linksOfProvider = StreamProvider.autoDispose
    .family<List<TitleLink>, ({MediaType type, int id})>(
      (ref, key) =>
          ref.watch(linkRepositoryProvider).watchLinks(key.type, key.id),
    );

/// Which catalogue title a source's title is.
final linkProvider = StreamProvider.autoDispose.family<TitleLink?, TitleKey>(
  (ref, key) => ref.watch(linkRepositoryProvider).watchLink(key),
);

/// Remembers which source title belongs to which catalogue title.
class LinkRepository {
  LinkRepository(this._db);

  final AppDatabase _db;

  Stream<List<TitleLink>> watchLinks(MediaType type, int anilistId) =>
      (_db.select(_db.links)
            ..where(
              (t) => t.type.equalsValue(type) & t.anilistId.equals(anilistId),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.chosenAt)]))
          .watch();

  Stream<TitleLink?> watchLink(TitleKey key) =>
      (_db.select(_db.links)..where((t) => _is(t, key))).watchSingleOrNull();

  /// A catalogue title has one title per source, so this replaces the last.
  Future<void> set(TitleKey key, MediaIds ids) => _db.transaction(() async {
    await (_db.delete(_db.links)..where(
          (t) =>
              t.sourceId.equals(key.sourceId) &
              t.type.equalsValue(key.type) &
              t.anilistId.equals(ids.anilist),
        ))
        .go();
    await _db
        .into(_db.links)
        .insertOnConflictUpdate(
          LinksCompanion.insert(
            sourceId: key.sourceId,
            entryId: key.entryId,
            type: key.type,
            anilistId: ids.anilist,
            malId: Value(ids.mal),
            chosenAt: DateTime.now(),
          ),
        );
  });

  Future<void> remove(TitleKey key) =>
      (_db.delete(_db.links)..where((t) => _is(t, key))).go();

  Expression<bool> _is($LinksTable t, TitleKey key) =>
      t.sourceId.equals(key.sourceId) & t.entryId.equals(key.entryId);
}

extension TitleLinkX on TitleLink {
  TitleKey get key => (sourceId: sourceId, entryId: entryId, type: type);

  MediaIds get ids => MediaIds(anilist: anilistId, mal: malId);
}
