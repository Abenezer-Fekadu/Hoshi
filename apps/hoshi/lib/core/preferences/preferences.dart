import 'package:drift/drift.dart'
    show BooleanExpressionOperators, StringExpressionOperators;
import 'package:flutter/foundation.dart' show immutable, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database.dart';
import '../providers.dart';
import 'setting.dart';
import 'settings.dart';

export 'setting.dart';
export 'settings.dart';

/// What the person has set. Read with `preferences.get(Settings.theme)`.
@immutable
class AppPreferences {
  const AppPreferences([this._values = const {}]);

  /// By [Setting.key], as stored.
  final Map<String, String> _values;

  T get<T extends Object>(Setting<T> setting) {
    final text = _values[setting.key];
    return text == null
        ? setting.fallback
        : setting.decode(text) ?? setting.fallback;
  }

  AppPreferences having<T extends Object>(Setting<T> setting, T value) =>
      AppPreferences({..._values, setting.key: setting.encode(value)});

  /// Whether to leave no trace of what is opened from an extension, because of
  /// incognito mode or because the person said so about that one.
  bool isPrivate(String sourceId) =>
      get(Settings.incognito) ||
      idsIn(get(Settings.privateExtensions)).contains(sourceId);
}

/// What is in a setting that holds several, such as [Settings.privateExtensions].
List<String> idsIn(String text) => [
  for (final id in text.split(','))
    if (id.isNotEmpty) id,
];

/// See `PlayerStorage`.
const playerKeyPrefix = 'lumen:';

Future<AppPreferences> loadPreferences(AppDatabase database) async {
  // The player keeps its own, larger values in the same table.
  final rows = await (database.select(
    database.preferences,
  )..where((t) => t.key.like('$playerKeyPrefix%').not())).get();
  return AppPreferences(renewed({for (final row in rows) row.key: row.value}));
}

/// Carries over what was set before a setting was divided into several.
@visibleForTesting
Map<String, String> renewed(Map<String, String> values) {
  final mode = values['readingMode'];
  final strip = mode == 'vertical';
  final skips = values[Settings.skipOpenings.key];
  return {
    if (mode != null) ...{
      Settings.readerLayout.key: strip
          ? ReaderLayout.strip.name
          : ReaderLayout.paged.name,
      Settings.readerDirection.key: strip ? ReaderDirection.down.name : mode,
    },
    // This was one switch for both.
    Settings.skipEndings.key: ?skips,
    ...values,
  };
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

  AppPreferences get current => state;

  Future<void> set<T extends Object>(Setting<T> setting, T value) async {
    state = state.having(setting, value);
    final database = ref.read(databaseProvider);
    await database
        .into(database.preferences)
        .insertOnConflictUpdate(
          PreferencesCompanion.insert(
            key: setting.key,
            value: setting.encode(value),
          ),
        );
  }

  /// Goes back to asking all servers in the order of the list, also where
  /// another one was chosen in the player.
  Future<void> forgetServerChoices() async {
    final database = ref.read(databaseProvider);
    await (database.delete(
      database.preferences,
    )..where((t) => t.key.like('${Settings.server('').key}%'))).go();
    await reload();
  }

  /// Asks for each title again whether to keep the lists up to date with it.
  Future<void> forgetUpdateAnswers() async {
    final database = ref.read(databaseProvider);
    final any = Settings.updatesOf(0).key.replaceFirst(RegExp(r'0$'), '%');
    await (database.delete(
      database.preferences,
    )..where((t) => t.key.like(any))).go();
    await reload();
  }

  /// Everything back to how it was, but for what belongs to this device or to
  /// an account.
  Future<void> reset() async {
    final database = ref.read(databaseProvider);
    await (database.delete(database.preferences)..where(
          (t) =>
              t.key.like('$playerKeyPrefix%').not() &
              t.key.isNotIn([
                for (final setting in Settings.keptOnReset) setting.key,
              ]) &
              t.key.like('%${Settings.clientIdSuffix}').not(),
        ))
        .go();
    await reload();
  }

  /// After the stored values were changed from outside, by a backup.
  Future<void> reload() async =>
      state = await loadPreferences(ref.read(databaseProvider));
}

extension WatchSetting on WidgetRef {
  /// Rebuilds only when [setting] changes. Works with settings that are
  /// comparable, which is all but [ChoiceSet].
  T setting<T extends Object>(Setting<T> setting) =>
      watch(preferencesProvider.select((p) => p.get(setting)));

  Future<void> change<T extends Object>(Setting<T> setting, T value) =>
      read(preferencesProvider.notifier).set(setting, value);
}
