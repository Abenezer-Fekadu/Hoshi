import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart' show MediaType;

part 'database.g.dart';

/// Kept with the app's private data, not in the person's Documents folder.
QueryExecutor _open() => driftDatabase(
  name: 'hoshi',
  native: const DriftNativeOptions(
    databaseDirectory: getApplicationSupportDirectory,
  ),
);

/// Repositories the person has added.
class Repositories extends Table {
  TextColumn get url => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {url};
}

/// Installed extensions. The script is stored with its manifest so that an
/// update replaces both in a single write.
class Extensions extends Table {
  TextColumn get id => text()();
  TextColumn get manifest => text()();
  TextColumn get script => text()();
  TextColumn get repositoryUrl => text()();

  /// JSON object of setting key to value. Only values the person changed.
  TextColumn get settings => text().withDefault(const Constant('{}'))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Titles we need to remember: saved to the library, or opened at least once.
@DataClassName('SavedTitle')
class Titles extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get type => textEnum<MediaType>()();
  TextColumn get name => text()();
  TextColumn get coverUrl => text().nullable()();

  /// JSON object of the headers the cover needs.
  TextColumn get coverHeaders => text().withDefault(const Constant('{}'))();

  /// Null when the title is not in the library.
  DateTimeColumn get savedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId};
}

/// How far each episode or chapter has been watched or read.
@DataClassName('UnitProgress')
class Progress extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get unitId => text()();
  TextColumn get unitTitle => text()();

  /// Seconds for an episode, pages for a chapter.
  IntColumn get position => integer()();
  IntColumn get total => integer()();
  BoolColumn get completed => boolean()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId, unitId};
}

/// Which title of the catalogue a source's title is. This is what lets reading
/// at a source count towards a list.
@DataClassName('TitleLink')
class Links extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get type => textEnum<MediaType>()();
  IntColumn get anilistId => integer()();
  IntColumn get malId => integer().nullable()();

  /// A title can be found at several sources. The one chosen last is used.
  DateTimeColumn get chosenAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId};
}

/// Progress that a tracker has not been told about yet, for example because
/// there was no connection.
@DataClassName('PendingUpdate')
class PendingUpdates extends Table {
  TextColumn get trackerId => text()();
  IntColumn get mediaId => integer()();
  IntColumn get progress => integer()();

  @override
  Set<Column> get primaryKey => {trackerId, mediaId};
}

class Preferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Repositories,
    Extensions,
    Titles,
    Progress,
    Links,
    PendingUpdates,
    Preferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// When a table changes, raise this and add a step to [migration].
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(links);
        await m.createTable(pendingUpdates);
      }
    },
  );
}
