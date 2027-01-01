import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:tracker_api/tracker_api.dart' show FavouriteKind, ListStatus;

part 'database.g.dart';

/// Kept with the app's private data, not in the person's Documents folder.
QueryExecutor _open() => driftDatabase(
  name: 'hoshi',
  native: const DriftNativeOptions(
    databaseDirectory: getApplicationSupportDirectory,
    setup: _patient,
  ),
);

/// The check for new episodes has a connection of its own while the app is
/// closed, or even open. Whoever comes second waits for a moment.
void _patient(CommonDatabase database) =>
    database.execute('PRAGMA busy_timeout = 8000');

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

  /// Some trackers count anime and manga separately.
  TextColumn get type => textEnum<MediaType>()();
  IntColumn get mediaId => integer()();

  /// How far to move the list forward. Below 0 for not at all.
  IntColumn get progress => integer()();

  /// How far to set it back before that, and how far it was then. Null when
  /// nothing was taken back.
  IntColumn get backTo => integer().nullable()();
  IntColumn get backFrom => integer().nullable()();

  @override
  Set<Column> get primaryKey => {trackerId, type, mediaId};
}

/// The person's own groups of titles.
@DataClassName('Category')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get position => integer()();
}

/// Which title is in which category. [sourceId] is [catalogueId] for a title
/// of the catalogue, whose number is then the [entryId].
@DataClassName('CategoryEntry')
class CategoryEntries extends Table {
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();

  @override
  Set<Column> get primaryKey => {categoryId, sourceId, entryId};
}

/// Not a name an extension can have.
const catalogueId = '@anilist';

enum DownloadState { waiting, running, paused, failed, done }

/// Episodes and chapters kept on this device, or on their way to it.
@DataClassName('Download')
class Downloads extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get unitId => text()();
  TextColumn get type => textEnum<MediaType>()();
  TextColumn get unitTitle => text()();
  RealColumn get number => real().nullable()();
  TextColumn get state => textEnum<DownloadState>()();

  /// Pages of a chapter, or bytes of an episode. 0 while that is not known.
  IntColumn get done => integer().withDefault(const Constant(0))();
  IntColumn get total => integer().withDefault(const Constant(0))();

  /// On disk, once finished.
  IntColumn get bytes => integer().withDefault(const Constant(0))();

  /// JSON of what is in its folder; see `DownloadedFiles`.
  TextColumn get files => text().withDefault(const Constant(''))();
  TextColumn get problem => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  /// Where it is inside the folder for downloads. Null for those from before
  /// folders had names that people can read.
  TextColumn get folder => text().nullable()();

  /// The version of an episode the person asked for, such as "720p". Null for
  /// the one in the settings.
  TextColumn get quality => text().nullable()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId, unitId};
}

/// Episodes and chapters the person wants to find again.
@DataClassName('Bookmark')
class Bookmarks extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get unitId => text()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId, unitId};
}

/// What the person follows on their list, copied from there so that looking for
/// new episodes needs no account.
@DataClassName('Follow')
class Follows extends Table {
  TextColumn get type => textEnum<MediaType>()();
  IntColumn get anilistId => integer()();
  TextColumn get name => text()();

  /// Only planned, not begun.
  BoolColumn get planned => boolean()();

  @override
  Set<Column> get primaryKey => {type, anilistId};
}

/// How far a title was out when it was looked at last. [sourceId] is
/// [catalogueId] for what the catalogue says about broadcasts.
@DataClassName('ReleaseMark')
class ReleaseMarks extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();

  /// The highest number, and how many there are.
  RealColumn get highest => real()();
  IntColumn get count => integer()();
  DateTimeColumn get checkedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId};
}

/// New episodes and chapters that were found, newest last.
@DataClassName('NewUnit')
class Releases extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => textEnum<MediaType>()();
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get name => text()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get coverHeaders => text().withDefault(const Constant('{}'))();

  /// Such as "Episode 5" or "Chapters 11 to 13".
  TextColumn get label => text()();
  DateTimeColumn get foundAt => dateTime()();
  BoolColumn get seen => boolean().withDefault(const Constant(false))();
}

/// Announcements of the trackers, as far as the person wants them.
@DataClassName('StoredNotice')
class Notices extends Table {
  /// Begins with the service, as in "anilist:12".
  TextColumn get id => text()();

  /// The name of a `NoticeKind`.
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get picture => text().nullable()();
  TextColumn get link => text().nullable()();

  /// The title in the catalogue it is about.
  TextColumn get mediaType => textEnum<MediaType>().nullable()();
  IntColumn get mediaId => integer().nullable()();
  DateTimeColumn get at => dateTime()();
  BoolColumn get seen => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

enum FavouriteState {
  /// Only on this device.
  here,

  /// To be added at the service, once there is a connection.
  adding,

  /// To be taken away there. Not shown any more.
  removing,

  /// The service has it as well.
  there,
}

/// What the person likes best: titles, characters and people of the catalogue.
@DataClassName('SavedFavourite')
class Favourites extends Table {
  TextColumn get kind => textEnum<FavouriteKind>()();

  /// The number in the catalogue. Every kind counts for itself.
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get coverUrl => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();
  TextColumn get state => textEnum<FavouriteState>()();

  @override
  Set<Column> get primaryKey => {kind, id};
}

/// What the person wrote about a title, as Markdown. [sourceId] is
/// [catalogueId] for a title of the catalogue.
@DataClassName('TitleNote')
class Notes extends Table {
  TextColumn get sourceId => text()();
  TextColumn get entryId => text()();
  TextColumn get body => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sourceId, entryId};
}

/// The list of somebody without an account, in numbers of the catalogue.
@DataClassName('ListedTitle')
class ListedTitles extends Table {
  TextColumn get type => textEnum<MediaType>()();
  IntColumn get anilistId => integer()();
  TextColumn get status => textEnum<ListStatus>()();
  IntColumn get progress => integer()();
  IntColumn get volumes => integer()();
  IntColumn get score => integer()();
  IntColumn get repeats => integer()();
  DateTimeColumn get startedOn => dateTime().nullable()();
  DateTimeColumn get finishedOn => dateTime().nullable()();
  TextColumn get notes => text()();

  /// JSON of what the catalogue said about the title, and when.
  TextColumn get media => text().nullable()();
  DateTimeColumn get mediaAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {type, anilistId};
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
    Categories,
    CategoryEntries,
    Downloads,
    Bookmarks,
    Follows,
    ReleaseMarks,
    Releases,
    Notices,
    Favourites,
    Notes,
    ListedTitles,
    Preferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// When a table changes, raise this and add a step to [migration].
  @override
  int get schemaVersion => 12;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(links);
        await m.createTable(pendingUpdates);
      }
      if (from < 3) {
        await m.createTable(categories);
        await m.createTable(categoryEntries);
        await m.createTable(downloads);
      }
      if (from >= 2 && from < 4) {
        // Everything waiting was for AniList, whose numbers are in the links.
        await m.alterTable(
          TableMigration(
            pendingUpdates,
            newColumns: [
              pendingUpdates.type,
              pendingUpdates.backTo,
              pendingUpdates.backFrom,
            ],
            columnTransformer: {
              pendingUpdates.type: const CustomExpression<String>(
                'COALESCE((SELECT l.type FROM links l '
                "WHERE l.anilist_id = media_id LIMIT 1), 'anime')",
              ),
            },
          ),
        );
      }
      if (from < 5) {
        await m.createTable(bookmarks);
        await m.createTable(follows);
        await m.createTable(releaseMarks);
        await m.createTable(releases);
      }
      if (from < 6) await m.createTable(notices);
      if (from >= 3 && from < 7) {
        await m.addColumn(downloads, downloads.folder);
      }
      if (from < 8) await m.createTable(favourites);
      if (from < 9) await m.createTable(notes);
      if (from >= 3 && from < 10) {
        await m.addColumn(downloads, downloads.quality);
      }
      // Before version 4 the table was made anew above, with all its columns.
      if (from >= 4 && from < 11) {
        await m.addColumn(pendingUpdates, pendingUpdates.backTo);
        await m.addColumn(pendingUpdates, pendingUpdates.backFrom);
      }
      if (from < 12) await m.createTable(listedTitles);
    },
    beforeOpen: (_) async {
      // Off by default in SQLite. Deleting a category empties it.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
