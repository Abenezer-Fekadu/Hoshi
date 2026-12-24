import 'package:drift/drift.dart'
    show BooleanExpressionOperators, StringExpressionOperators;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../database/database.dart';
import '../providers.dart';

enum ReadingMode {
  rightToLeft('Right to left', 'Pages, the way manga is printed'),
  leftToRight('Left to right', 'Pages, the way Western comics are printed'),
  vertical('Vertical scroll', 'One long strip, best for webtoons');

  const ReadingMode(this.label, this.description);

  final String label;
  final String description;
}

/// The main screen to open the app on.
enum StartPage {
  home('Home'),
  discover('Discover'),
  history('History');

  const StartPage(this.label);

  final String label;
}

/// How the episodes or chapters of a title are laid out.
enum UnitLayout {
  list('List'),
  grid('Numbers');

  const UnitLayout(this.label);

  final String label;
}

@immutable
class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.accent = Accent.vermilion,
    this.readingMode = ReadingMode.rightToLeft,
    this.autoplayNext = true,
    this.mediaType = MediaType.anime,
    this.titleLanguage = TitleLanguage.english,
    this.startPage = StartPage.home,
    this.layouts = const {
      MediaType.anime: UnitLayout.list,
      MediaType.manga: UnitLayout.list,
    },
    this.sources = const {},
    this.updateLists = true,
    this.anilistClientId = '',
    this.checkForUpdates = true,
    this.lastVersion = '',
    this.announcedVersion = '',
  });

  /// Unknown or missing values fall back to the defaults.
  factory AppPreferences.fromMap(Map<String, String> values) {
    const defaults = AppPreferences();
    T read<T extends Enum>(String key, List<T> all, T fallback) =>
        all.asNameMap()[values[key]] ?? fallback;
    return AppPreferences(
      themeMode: read('themeMode', ThemeMode.values, defaults.themeMode),
      accent: read('accent', Accent.values, defaults.accent),
      readingMode: read(
        'readingMode',
        ReadingMode.values,
        defaults.readingMode,
      ),
      autoplayNext: values['autoplayNext'] != 'false',
      mediaType: read('mediaType', MediaType.values, defaults.mediaType),
      titleLanguage: read(
        'titleLanguage',
        TitleLanguage.values,
        defaults.titleLanguage,
      ),
      startPage: read('startPage', StartPage.values, defaults.startPage),
      layouts: {
        for (final type in MediaType.values)
          type: read(
            'layout.${type.name}',
            UnitLayout.values,
            defaults.layouts[type]!,
          ),
      },
      sources: {
        for (final type in MediaType.values)
          type: ?values['source.${type.name}'],
      },
      updateLists: values['updateLists'] != 'false',
      anilistClientId: values['anilistClientId'] ?? '',
      checkForUpdates: values['checkForUpdates'] != 'false',
      lastVersion: values['lastVersion'] ?? '',
      announcedVersion: values['announcedVersion'] ?? '',
    );
  }

  final ThemeMode themeMode;
  final Accent accent;
  final ReadingMode readingMode;
  final bool autoplayNext;

  /// Whether Library and Browse are showing anime or manga.
  final MediaType mediaType;

  final TitleLanguage titleLanguage;
  final StartPage startPage;
  final Map<MediaType, UnitLayout> layouts;

  /// The extension to look in first. An empty id means no preference.
  final Map<MediaType, String> sources;

  /// Tell trackers when an episode or chapter is finished.
  final bool updateLists;

  /// Only used when the app was built without one; see `accounts.dart`.
  final String anilistClientId;

  /// Look for a new version of the app when it opens.
  final bool checkForUpdates;

  /// The version that ran last, to tell when the app was updated.
  final String lastVersion;

  /// The newest version the person was told about.
  final String announcedVersion;

  Map<String, String> toMap() => {
    'themeMode': themeMode.name,
    'accent': accent.name,
    'readingMode': readingMode.name,
    'autoplayNext': '$autoplayNext',
    'mediaType': mediaType.name,
    'titleLanguage': titleLanguage.name,
    'startPage': startPage.name,
    for (final MapEntry(:key, :value) in layouts.entries)
      'layout.${key.name}': value.name,
    for (final MapEntry(:key, :value) in sources.entries)
      'source.${key.name}': value,
    'updateLists': '$updateLists',
    'anilistClientId': anilistClientId,
    'checkForUpdates': '$checkForUpdates',
    'lastVersion': lastVersion,
    'announcedVersion': announcedVersion,
  };

  AppPreferences copyWith({
    ThemeMode? themeMode,
    Accent? accent,
    ReadingMode? readingMode,
    bool? autoplayNext,
    MediaType? mediaType,
    TitleLanguage? titleLanguage,
    StartPage? startPage,
    Map<MediaType, UnitLayout>? layouts,
    Map<MediaType, String>? sources,
    bool? updateLists,
    String? anilistClientId,
    bool? checkForUpdates,
    String? lastVersion,
    String? announcedVersion,
  }) => AppPreferences(
    themeMode: themeMode ?? this.themeMode,
    accent: accent ?? this.accent,
    readingMode: readingMode ?? this.readingMode,
    autoplayNext: autoplayNext ?? this.autoplayNext,
    mediaType: mediaType ?? this.mediaType,
    titleLanguage: titleLanguage ?? this.titleLanguage,
    startPage: startPage ?? this.startPage,
    layouts: {...this.layouts, ...?layouts},
    sources: {...this.sources, ...?sources},
    updateLists: updateLists ?? this.updateLists,
    anilistClientId: anilistClientId ?? this.anilistClientId,
    checkForUpdates: checkForUpdates ?? this.checkForUpdates,
    lastVersion: lastVersion ?? this.lastVersion,
    announcedVersion: announcedVersion ?? this.announcedVersion,
  );
}

/// See `PlayerStorage`.
const playerKeyPrefix = 'lumen:';

Future<AppPreferences> loadPreferences(AppDatabase database) async {
  // The player keeps its own, larger values in the same table.
  final rows = await (database.select(
    database.preferences,
  )..where((t) => t.key.like('$playerKeyPrefix%').not())).get();
  return AppPreferences.fromMap({for (final row in rows) row.key: row.value});
}

/// Loaded before the first frame (see `main.dart`), so that the app never
/// flashes in the wrong theme.
final initialPreferencesProvider = Provider<AppPreferences>(
  (ref) => const AppPreferences(),
);

final preferencesProvider =
    NotifierProvider<PreferencesNotifier, AppPreferences>(
      PreferencesNotifier.new,
    );

class PreferencesNotifier extends Notifier<AppPreferences> {
  @override
  AppPreferences build() => ref.watch(initialPreferencesProvider);

  Future<void> update(AppPreferences Function(AppPreferences) change) async {
    state = change(state);
    final database = ref.read(databaseProvider);
    await database.batch(
      (batch) => batch.insertAllOnConflictUpdate(database.preferences, [
        for (final MapEntry(:key, :value) in state.toMap().entries)
          PreferencesCompanion.insert(key: key, value: value),
      ]),
    );
  }
}
