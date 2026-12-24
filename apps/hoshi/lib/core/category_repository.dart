import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database/database.dart';
import 'providers.dart';

/// A title in a category: one from a source, or one of the catalogue.
typedef CategoryMember = ({String sourceId, String entryId});

CategoryMember catalogueMember(int id) =>
    (sourceId: catalogueId, entryId: '$id');

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(ref.watch(databaseProvider)),
);

final categoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchAll(),
);

/// The titles of every category, by its id.
final categoryMembersProvider = StreamProvider<Map<int, Set<CategoryMember>>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchMembers(),
);

final categoryTitlesProvider = StreamProvider<Map<int, List<SavedTitle>>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchTitles(),
);

/// The person's own lists. The app calls them lists; here they are categories
/// to tell them apart from the lists of a tracker.
class CategoryRepository {
  const CategoryRepository(this._db);

  final AppDatabase _db;

  Stream<List<Category>> watchAll() =>
      (_db.select(_db.categories)..orderBy([
            (t) => OrderingTerm.asc(t.position),
            (t) => OrderingTerm.asc(t.id),
          ]))
          .watch();

  Stream<Map<int, Set<CategoryMember>>> watchMembers() =>
      _db.select(_db.categoryEntries).watch().map((rows) {
        final members = <int, Set<CategoryMember>>{};
        for (final row in rows) {
          (members[row.categoryId] ??= {}).add((
            sourceId: row.sourceId,
            entryId: row.entryId,
          ));
        }
        return members;
      });

  /// What is in each category, the last added first.
  Stream<Map<int, List<SavedTitle>>> watchTitles() {
    final query =
        _db.select(_db.categoryEntries).join([
          innerJoin(
            _db.titles,
            _db.titles.sourceId.equalsExp(_db.categoryEntries.sourceId) &
                _db.titles.entryId.equalsExp(_db.categoryEntries.entryId),
          ),
        ])..orderBy([
          OrderingTerm.desc(
            const CustomExpression<int>('category_entries.rowid'),
          ),
        ]);
    return query.watch().map((rows) {
      final titles = <int, List<SavedTitle>>{};
      for (final row in rows) {
        (titles[row.readTable(_db.categoryEntries).categoryId] ??= []).add(
          row.readTable(_db.titles),
        );
      }
      return titles;
    });
  }

  /// Returns the category of that name, which may be there already.
  Future<int> create(String name) => _db.transaction(() async {
    final all = await _db.select(_db.categories).get();
    for (final category in all) {
      if (category.name.toLowerCase() == name.trim().toLowerCase()) {
        return category.id;
      }
    }
    final last = all.fold(-1, (max, c) => c.position > max ? c.position : max);
    return _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(name: name.trim(), position: last + 1),
        );
  });

  Future<void> rename(int id, String name) =>
      (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
        CategoriesCompanion(name: Value(name.trim())),
      );

  /// The titles in it are kept.
  Future<void> delete(int id) =>
      (_db.delete(_db.categories)..where((t) => t.id.equals(id))).go();

  Future<void> reorder(List<int> ids) => _db.batch((batch) {
    for (final (position, id) in ids.indexed) {
      batch.update(
        _db.categories,
        CategoriesCompanion(position: Value(position)),
        where: (t) => t.id.equals(id),
      );
    }
  });

  Future<void> put(CategoryMember title, int category, {required bool inside}) {
    final row = CategoryEntry(
      categoryId: category,
      sourceId: title.sourceId,
      entryId: title.entryId,
    );
    return inside
        ? _db.into(_db.categoryEntries).insertOnConflictUpdate(row)
        : _db.delete(_db.categoryEntries).delete(row);
  }
}
