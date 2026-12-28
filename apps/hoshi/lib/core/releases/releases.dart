import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';
import 'package:workmanager/workmanager.dart';

import '../database/database.dart';
import '../downloads/downloads.dart' show networkCheckProvider;
import '../log/app_log.dart';
import '../net/names.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../sources/source_providers.dart';
import '../tracking/catalogue_providers.dart';
import '../tracking/my_list.dart';
import 'notices.dart';
import 'notifications.dart';
import 'release_check.dart';

export 'release_check.dart' show NewUnitX, rangeLabel;

/// What was found, newest first.
final newUnitsProvider = StreamProvider<List<NewUnit>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.releases)
        ..orderBy([
          (t) => OrderingTerm.desc(t.foundAt),
          (t) => OrderingTerm.desc(t.id),
        ])
        ..limit(500))
      .watch();
});

/// How much of what was found or announced the person has not seen.
final unseenProvider = Provider<int>(
  (ref) =>
      (ref.watch(newUnitsProvider).value ?? const [])
          .where((unit) => !unit.seen)
          .length +
      (ref.watch(noticesProvider).value ?? const [])
          .where((notice) => !notice.seen)
          .length,
);

/// How the last check went.
class CheckResult {
  const CheckResult(this.at, {required this.found, required this.failed});

  static CheckResult? parse(String text) {
    try {
      final json = jsonDecode(text) as Map;
      return CheckResult(
        DateTime.parse(json['at'] as String),
        found: json['found'] as int,
        failed: json['failed'] as int,
      );
    } on Object {
      return null; // There was none yet.
    }
  }

  final DateTime at;
  final int found;

  /// Titles that could not be looked at.
  final int failed;

  @override
  String toString() => jsonEncode({
    'at': at.toIso8601String(),
    'found': found,
    'failed': failed,
  });
}

/// Starts the check that runs while the app is closed. Replaced in tests.
abstract interface class BackgroundWork {
  Future<void> schedule(Duration every, {required bool wifiOnly});
  Future<void> cancel();
}

/// Elsewhere the app looks when it is opened, and while it is open.
final bool checksWhileClosed = Platform.isAndroid;

final backgroundWorkProvider = Provider<BackgroundWork>(
  (ref) => const _WorkManager(),
);

class _WorkManager implements BackgroundWork {
  const _WorkManager();

  static const _name = 'releases';
  static Future<void>? _ready;

  @override
  Future<void> schedule(Duration every, {required bool wifiOnly}) async {
    if (!checksWhileClosed) return;
    await (_ready ??= Workmanager().initialize(releaseWorker));
    await Workmanager().registerPeriodicTask(
      _name,
      _name,
      frequency: every,
      // The app looks itself while it is open.
      initialDelay: every,
      constraints: Constraints(
        networkType: wifiOnly ? NetworkType.unmetered : NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
      // Keeps its place when nothing changed, or opening the app often would
      // put it off again and again.
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  @override
  Future<void> cancel() async {
    if (!checksWhileClosed) return;
    await (_ready ??= Workmanager().initialize(releaseWorker));
    await Workmanager().cancelByUniqueName(_name);
  }
}

/// Where Android starts the app without a screen.
@pragma('vm:entry-point')
void releaseWorker() => Workmanager().executeTask((_, _) async {
  final database = AppDatabase();
  final preferences = await loadPreferences(database);
  AppLog.instance
    ..requests = preferences.get(Settings.logRequests)
    ..keep = preferences.get(Settings.keepLog)
    ..listen();
  SiteNames.instance.mode = preferences.get(Settings.nameLookup);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      databaseProvider.overrideWithValue(database),
      initialPreferencesProvider.overrideWithValue(preferences),
    ],
  );
  try {
    await checkForReleases(container.read);
  } on Object catch (error, stack) {
    AppLog.instance.problem('The check for releases ended', error, stack);
  } finally {
    container.dispose();
    await database.close();
    await AppLog.instance.flush();
  }
  // Trying again at once would not help. The next one is not far.
  return true;
});

/// Looks once and tells the person what is new. [types] is for somebody who
/// asks: also what they do not want notifications about.
Future<CheckResult> checkForReleases(
  T Function<T>(ProviderListenable<T> provider) read, {
  Set<MediaType>? types,
}) async {
  final database = read(databaseProvider);
  final check = ReleaseCheck(
    db: database,
    catalogue: read(catalogueProvider),
    sourceOf: (id) => read(sourceProvider(id).future),
    preferences: read(preferencesProvider),
    types: types,
  );
  final found = await check.run();
  final notices = await checkForNotices(read);
  final result = CheckResult(
    DateTime.now(),
    found: found.length + notices.found.length,
    failed: check.failed + notices.failed,
  );
  debugPrint(
    'Checked for releases: ${found.length} new, ${notices.found.length} '
    'announced, ${result.failed} failed',
  );
  await read(preferencesProvider.notifier).set(Settings.lastCheck, '$result');
  await (database.delete(database.releases)..where(
        (t) => t.foundAt.isSmallerThanValue(
          DateTime.now().subtract(const Duration(days: 90)),
        ),
      ))
      .go();
  try {
    final preferences = read(preferencesProvider);
    await read(notificationsProvider).show([
      for (final unit in found)
        if (preferences.get(Settings.notify(unit.type))) unit,
    ]);
    await read(notificationsProvider).showNotices(notices.found);
  } on Object catch (error) {
    debugPrint('The notification could not be shown: $error');
  }
  return result;
}

/// Whether the person wants to be told about anything that has to be looked
/// for.
bool wantsChecks(AppPreferences preferences) =>
    MediaType.values.any((t) => preferences.get(Settings.notify(t))) ||
    wantsNotices(preferences);

/// Whether it is looking right now. Watched by the app's frame, which keeps
/// everything about releases going.
final releasesProvider = NotifierProvider<ReleaseKeeper, bool>(
  ReleaseKeeper.new,
);

class ReleaseKeeper extends Notifier<bool> {
  Future<CheckResult>? _running;

  @override
  bool build() {
    final wanted = [
      for (final type in MediaType.values)
        if (ref.watch(
          preferencesProvider.select((p) => p.get(Settings.notify(type))),
        ))
          type,
    ];
    final on = ref.watch(preferencesProvider.select(wantsChecks));
    final hours = ref.watch(
      preferencesProvider.select((p) => p.get(Settings.notifyEvery)),
    );
    final wifiOnly = ref.watch(
      preferencesProvider.select((p) => p.get(Settings.notifyWifiOnly)),
    );
    final work = ref.watch(backgroundWorkProvider);
    (!on
            ? work.cancel()
            : work.schedule(Duration(hours: hours.round()), wifiOnly: wifiOnly))
        .catchError(
          (Object error) => debugPrint('Checks are not planned: $error'),
        );
    if (!on) return false;
    for (final type in wanted) {
      ref.listen(myListProvider(type), (_, list) {
        if (!list.isLoading && list.hasValue) _follow(type, list.value);
      }, fireImmediately: true);
    }
    final timer = Timer.periodic(
      const Duration(minutes: 20),
      (_) => checkIfDue().ignore(),
    );
    ref.onDispose(timer.cancel);
    return false;
  }

  /// Copies what is needed of the list, for when there is no account at hand.
  Future<void> _follow(MediaType type, List<ListItem>? list) async {
    final db = ref.read(databaseProvider);
    final nameOf = ref.read(titleOfProvider);
    final rows = [
      for (final ListItem(:media, :entry) in list ?? const <ListItem>[])
        if (switch (entry.status) {
              ListStatus.current ||
              ListStatus.repeating ||
              ListStatus.planning => true,
              _ => false,
            } &&
            !(type == MediaType.anime && media.status == AiringStatus.finished))
          Follow(
            type: type,
            anilistId: media.ids.anilist,
            name: nameOf(media),
            planned: entry.status == ListStatus.planning,
          ),
    ];
    await db.transaction(() async {
      await (db.delete(
        db.follows,
      )..where((t) => t.type.equalsValue(type))).go();
      await db.batch(
        (batch) => batch.insertAllOnConflictUpdate(db.follows, rows),
      );
    });
  }

  /// When the app comes to the front: the check in the background may have
  /// found something that this side does not know of.
  Future<void> resumed() async {
    final db = ref.read(databaseProvider);
    db.markTablesUpdated([db.releases, db.notices]);
    final stored = await (db.select(
      db.preferences,
    )..where((t) => t.key.equals(Settings.lastCheck.key))).getSingleOrNull();
    if (!ref.mounted) return;
    if (stored != null &&
        stored.value != ref.read(preferencesProvider).get(Settings.lastCheck)) {
      await ref
          .read(preferencesProvider.notifier)
          .set(Settings.lastCheck, stored.value);
    }
    await checkIfDue();
  }

  Future<void> checkIfDue() async {
    final preferences = ref.read(preferencesProvider);
    if (!wantsChecks(preferences)) return;
    final last = CheckResult.parse(preferences.get(Settings.lastCheck));
    final every = Duration(
      hours: preferences.get(Settings.notifyEvery).round(),
    );
    if (last != null && DateTime.now().difference(last.at) < every) return;
    if (preferences.get(Settings.notifyWifiOnly) &&
        !await ref.read(networkCheckProvider)()) {
      return;
    }
    if (ref.mounted) await check();
  }

  /// Looks for everything the person follows, whether or not they want to be
  /// told about it.
  Future<CheckResult> checkAll() async {
    // One that is running may only be about a part of it.
    await _running?.then<void>((_) {}, onError: (_) {});
    return _run(MediaType.values.toSet());
  }

  /// For the page that shows what came out: nobody should have to know about
  /// a button there.
  Future<void> checkIfOld() async {
    final preferences = ref.read(preferencesProvider);
    final last = CheckResult.parse(preferences.get(Settings.lastCheck));
    if (last != null &&
        DateTime.now().difference(last.at) < const Duration(hours: 6)) {
      return;
    }
    if (preferences.get(Settings.notifyWifiOnly) &&
        !await ref.read(networkCheckProvider)()) {
      return;
    }
    if (ref.mounted) await checkAll();
  }

  Future<CheckResult> check() => _run(null);

  Future<CheckResult> _run(Set<MediaType>? types) =>
      _running ??= _check(types).whenComplete(() {
        _running = null;
        if (ref.mounted) state = false;
      });

  Future<CheckResult> _check(Set<MediaType>? types) async {
    state = true;
    for (final type in types ?? const <MediaType>{}) {
      if (ref.read(preferencesProvider).get(Settings.notify(type))) continue;
      // Nobody copied the list so far.
      final list = ref.listen(myListProvider(type).future, (_, _) {});
      try {
        await _follow(
          type,
          await list.read().timeout(const Duration(seconds: 30)),
        );
      } on Object catch (error) {
        debugPrint('The list is as it was: $error');
      } finally {
        list.close();
      }
    }
    return checkForReleases(ref.read, types: types);
  }

  /// The person looked at the page with everything that is new.
  Future<void> markAllSeen() async {
    final db = ref.read(databaseProvider);
    await (db.update(db.releases)..where((t) => t.seen.not())).write(
      const ReleasesCompanion(seen: Value(true)),
    );
    await (db.update(db.notices)..where((t) => t.seen.not())).write(
      const NoticesCompanion(seen: Value(true)),
    );
    await _takeBack();
  }

  /// The person opened a title, so what is new about it is no news any more,
  /// wherever they came from.
  Future<void> markTitleSeen(TitleKey key) async {
    final db = ref.read(databaseProvider);
    final unseen = await (db.select(
      db.releases,
    )..where((t) => t.seen.not())).get();
    final unseenNotices = await (db.select(
      db.notices,
    )..where((t) => t.seen.not())).get();
    if (unseen.isEmpty && unseenNotices.isEmpty) return;

    // The same title can be known by its number and at several extensions.
    final link = key.sourceId == catalogueId
        ? null
        : await (db.select(db.links)..where(
                (t) =>
                    t.sourceId.equals(key.sourceId) &
                    t.entryId.equals(key.entryId),
              ))
              .getSingleOrNull();
    final number = key.sourceId == catalogueId
        ? int.tryParse(key.entryId)
        : link?.anilistId;
    final names = {
      (key.sourceId, key.entryId),
      if (number != null) ...{
        (catalogueId, '$number'),
        for (final row
            in await (db.select(db.links)..where(
                  (t) =>
                      t.type.equalsValue(key.type) & t.anilistId.equals(number),
                ))
                .get())
          (row.sourceId, row.entryId),
      },
    };
    final units = [
      for (final unit in unseen)
        if (unit.type == key.type &&
            names.contains((unit.sourceId, unit.entryId)))
          unit,
    ];
    final notices = [
      for (final notice in unseenNotices)
        if (number != null &&
            notice.mediaId == number &&
            notice.mediaType == key.type)
          notice,
    ];
    if (units.isEmpty && notices.isEmpty) return;
    await (db.update(db.releases)
          ..where((t) => t.id.isIn([for (final unit in units) unit.id])))
        .write(const ReleasesCompanion(seen: Value(true)));
    await (db.update(db.notices)
          ..where((t) => t.id.isIn([for (final one in notices) one.id])))
        .write(const NoticesCompanion(seen: Value(true)));
    final rest =
        units.length < unseen.length || notices.length < unseenNotices.length;
    // One notification can stand for several titles, so it goes with the last.
    await (rest ? _takeBack(units, notices) : _takeBack());
  }

  Future<void> _takeBack([
    List<NewUnit>? units,
    List<StoredNotice>? notices,
  ]) async {
    if (!ref.mounted) return;
    try {
      await ref
          .read(notificationsProvider)
          .clear(units: units, notices: notices);
    } on Object catch (error) {
      debugPrint('Notifications could not be taken back: $error');
    }
  }

  Future<void> forget(NewUnit unit) {
    final db = ref.read(databaseProvider);
    return (db.delete(db.releases)..where((t) => t.id.equals(unit.id))).go();
  }
}
