import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database/database.dart';
import 'providers.dart';
import 'sources/source_providers.dart';

final noteRepositoryProvider = Provider<NoteRepository>(
  (ref) => NoteRepository(ref.watch(databaseProvider)),
);

/// What the person wrote about a title. Empty when that is nothing.
final noteProvider = StreamProvider.autoDispose.family<String, TitleKey>(
  (ref, key) => ref.watch(noteRepositoryProvider).watch(key),
);

/// Notes in Markdown. A title has one, however it was opened: from the
/// catalogue or at any extension that it is linked to.
class NoteRepository {
  const NoteRepository(this._db);

  final AppDatabase _db;

  Stream<String> watch(TitleKey key) => _db
      // Only to hear of changes. What to read depends on the links.
      .customSelect('SELECT 1', readsFrom: {_db.notes, _db.links})
      .watch()
      .asyncMap((_) => read(key))
      .distinct();

  Future<String> read(TitleKey key) async {
    final (:notes, home: _) = await _find(key);
    return _joined(notes);
  }

  /// Nothing written takes the note away.
  Future<void> write(TitleKey key, String body) => _db.transaction(() async {
    final (:notes, :home) = await _find(key);
    if (_joined(notes) == body) return;
    // From before it was linked, or at another extension. What was in them is
    // in the new text, unless the person took it out.
    for (final note in notes) {
      await _db.delete(_db.notes).delete(note);
    }
    if (body.trim().isEmpty) return;
    await _db
        .into(_db.notes)
        .insertOnConflictUpdate(
          TitleNote(
            sourceId: home.$1,
            entryId: home.$2,
            body: body,
            updatedAt: DateTime.now(),
          ),
        );
  });

  static String _joined(List<TitleNote> notes) =>
      notes.map((note) => note.body).join('\n\n');

  /// Every note about the title, the last one first, and where it belongs.
  Future<({List<TitleNote> notes, (String, String) home})> _find(
    TitleKey key,
  ) async {
    final own = (key.sourceId, key.entryId);
    final links = await (_db.select(
      _db.links,
    )..where((t) => t.type.equalsValue(key.type))).get();
    final number = key.sourceId == catalogueId
        ? int.tryParse(key.entryId)
        : links
              .where((l) => (l.sourceId, l.entryId) == own)
              .firstOrNull
              ?.anilistId;
    final names = {
      own,
      if (number != null) ...{
        (catalogueId, '$number'),
        for (final link in links)
          if (link.anilistId == number) (link.sourceId, link.entryId),
      },
    };
    final notes =
        await (_db.select(_db.notes)
              ..where(
                (t) => t.entryId.isIn([for (final (_, entry) in names) entry]),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
    return (
      notes: [
        for (final note in notes)
          if (names.contains((note.sourceId, note.entryId))) note,
      ],
      home: number == null ? own : (catalogueId, '$number'),
    );
  }
}
