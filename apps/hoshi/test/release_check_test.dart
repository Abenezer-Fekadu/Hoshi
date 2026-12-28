import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/downloads.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/notifications.dart';
import 'package:hoshi/core/releases/releases.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/features/news/new_units_page.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

class _Catalogue implements Catalogue {
  /// The next episode of each title.
  final next = <int, int>{};
  Object? failure;

  @override
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids) async {
    if (failure != null) throw failure!;
    return [
      for (final id in ids)
        CatalogMedia(
          ids: MediaIds(anilist: id),
          type: type,
          titles: MediaTitles(english: 'Show $id'),
          status: AiringStatus.releasing,
          next: next[id] == null
              ? null
              : NextEpisode(
                  next[id]!,
                  DateTime.now().add(const Duration(days: 1)),
                ),
        ),
    ];
  }

  /// What was broadcast in the last days.
  var past = <Airing>[];

  @override
  Future<List<Airing>> airing(
    DateTime from,
    DateTime to, {
    List<int>? only,
  }) async => [
    for (final airing in past)
      if (only!.contains(airing.media.ids.anilist)) airing,
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Source implements MediaSource {
  final numbers = <String, List<double>>{};
  final dates = <double, DateTime>{};
  final asked = <String>[];

  @override
  Future<MediaDetails> details(String entryId, MediaType type) async {
    asked.add(entryId);
    if (!numbers.containsKey(entryId)) throw const SourceException('Away');
    return MediaDetails(
      entry: MediaEntry(id: entryId, type: type, title: 'Manga $entryId'),
      units: [
        for (final number in numbers[entryId]!)
          MediaUnit(
            id: '$number',
            title: 'Chapter $number',
            number: number,
            publishedAt: dates[number],
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications implements Notifications {
  final notices = <StoredNotice>[];

  @override
  Future<void> showNotices(List<StoredNotice> found) async =>
      notices.addAll(found);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  final shown = <List<String>>[];

  @override
  Future<bool> ask() async => true;

  @override
  Future<void> show(List<NewUnit> units) async =>
      shown.add([for (final unit in units) '${unit.name}: ${unit.label}']);

  /// What was taken back. Null is everything.
  final cleared = <List<String>?>[];

  @override
  Future<void> clear({
    Iterable<NewUnit>? units,
    Iterable<StoredNotice>? notices,
  }) async => cleared.add(
    units == null && notices == null
        ? null
        : [
            for (final unit in units ?? const <NewUnit>[]) unit.name,
            for (final notice in notices ?? const <StoredNotice>[]) notice.id,
          ],
  );
}

class _Work implements BackgroundWork {
  final log = <String>[];

  @override
  Future<void> schedule(Duration every, {required bool wifiOnly}) async =>
      log.add('every ${every.inHours}${wifiOnly ? ' wifi' : ''}');

  @override
  Future<void> cancel() async => log.add('cancel');
}

void main() {
  late AppDatabase db;
  late _Catalogue catalogue;
  late _Source source;
  late _Notifications notifications;
  late _Work work;
  late FakeTracker tracker;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    catalogue = _Catalogue();
    source = _Source();
    notifications = _Notifications();
    work = _Work();
    tracker = FakeTracker();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        catalogueProvider.overrideWithValue(catalogue),
        sourceProvider.overrideWith((ref, id) => source),
        notificationsProvider.overrideWithValue(notifications),
        backgroundWorkProvider.overrideWithValue(work),
        trackersProvider.overrideWithValue([tracker]),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
        networkCheckProvider.overrideWithValue(() async => true),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
  });

  Future<void> set<T extends Object>(Setting<T> setting, T value) =>
      container.read(preferencesProvider.notifier).set(setting, value);

  Future<void> follow(MediaType type, int id, {bool planned = false}) => db
      .into(db.follows)
      .insert(
        Follow(type: type, anilistId: id, name: 'Name $id', planned: planned),
      );

  Future<void> save(String id) => db
      .into(db.titles)
      .insert(
        TitlesCompanion.insert(
          sourceId: 's',
          entryId: id,
          type: MediaType.manga,
          name: 'Manga $id',
          savedAt: Value(DateTime.now()),
        ),
      );

  Future<CheckResult> check() => checkForReleases(container.read);

  test('takes note first and tells what comes after', () async {
    await set(Settings.notify(MediaType.anime), true);
    await follow(MediaType.anime, 1);
    await follow(MediaType.anime, 2, planned: true);
    catalogue.next.addAll({1: 5, 2: 5});
    expect((await check()).found, 0);
    expect((await check()).found, 0);
    catalogue.next.addAll({1: 6, 2: 6});
    expect((await check()).found, 1);
    expect(notifications.shown.last, ['Show 1: Episode 5']);
    // Only once, also when several came out.
    expect((await check()).found, 0);
    catalogue.next[1] = 9;
    await check();
    expect(notifications.shown.last, ['Show 1: Episodes 6 to 8']);

    // Taken note of from then on.
    await set(Settings.notifyPlanned, true);
    expect((await check()).found, 0);
    catalogue.next[2] = 7;
    expect((await check()).found, 1);
    expect(notifications.shown.last, ['Show 2: Episode 6']);
  });

  test('asks extensions about chapters', () async {
    await set(Settings.notify(MediaType.manga), true);
    await follow(MediaType.manga, 7);
    await db
        .into(db.links)
        .insert(
          LinksCompanion.insert(
            sourceId: 's',
            entryId: 'linked',
            type: MediaType.manga,
            anilistId: 7,
            chosenAt: DateTime.now(),
          ),
        );
    await save('saved');
    await save('away');
    await save('linked');
    source.numbers.addAll({
      'linked': [1, 2],
      'saved': [1],
    });
    final first = await check();
    expect((first.found, first.failed), (0, 1));
    expect(source.asked..sort(), ['away', 'linked', 'saved']);

    // Another version of an old chapter is not news.
    source.numbers['linked'] = [1, 1, 2, 3, 3.5];
    source.numbers['saved'] = [];
    expect((await check()).found, 1);
    expect(notifications.shown.last, ['Manga linked: Chapters 3 to 3.5']);
    source.numbers['saved'] = [1];
    expect((await check()).found, 0);

    await set(Settings.notifySaved, false);
    source.asked.clear();
    await check();
    expect(source.asked, ['linked']);
  });

  test('the first look fills in the last days, as nothing new', () async {
    final today = DateTime.now();
    DateTime ago(int days) => today.subtract(Duration(days: days));
    source
      ..numbers['saved'] = [1, 2, 3, 4]
      ..dates.addAll({1: ago(40), 2: ago(9), 3: ago(2), 4: ago(2)});
    await save('saved');
    await follow(MediaType.anime, 1);
    catalogue
      ..next[1] = 5
      ..past = [
        Airing((await catalogue.byIds(MediaType.anime, [1])).single, 4, ago(3)),
      ];
    // Asked for, without wanting to be told.
    final result = await checkForReleases(
      container.read,
      types: MediaType.values.toSet(),
    );
    expect((result.found, result.failed), (0, 0));
    container.listen(newUnitsProvider, (_, _) {});
    final found = await container.read(newUnitsProvider.future);
    expect(
      [for (final unit in found) '${unit.name}: ${unit.label}'],
      [
        'Manga saved: Chapters 3 to 4',
        'Show 1: Episode 4',
        'Manga saved: Chapter 2',
      ],
    );
    expect(found.any((unit) => !unit.seen), isFalse);

    source.numbers['saved'] = [1, 2, 3, 4, 5];
    final next = await checkForReleases(
      container.read,
      types: MediaType.values.toSet(),
    );
    expect(next.found, 1);
    expect(notifications.shown.expand((shown) => shown), isEmpty);
  });

  test('does not announce a saved title twice', () async {
    await set(Settings.notify(MediaType.anime), true);
    await follow(MediaType.anime, 1);
    catalogue.next[1] = 5;
    for (final name in ['name 1 ', 'Other']) {
      await db
          .into(db.titles)
          .insert(
            TitlesCompanion.insert(
              sourceId: 's',
              entryId: name,
              type: MediaType.anime,
              name: name,
              savedAt: Value(DateTime.now()),
            ),
          );
    }
    await check();
    expect(source.asked, ['Other']);
  });

  test('says when the catalogue is away', () async {
    await set(Settings.notify(MediaType.anime), true);
    await follow(MediaType.anime, 1);
    catalogue.failure = const TrackerException('Away', temporary: true);
    final result = await check();
    expect((result.found, result.failed), (0, 1));
    final stored = container.read(preferencesProvider).get(Settings.lastCheck);
    expect(CheckResult.parse(stored)!.failed, 1);
  });

  test('plans checks and copies the list only when wanted', () async {
    ListItem item(int id, ListStatus status) => ListItem(
      CatalogMedia(
        ids: MediaIds(anilist: id),
        type: MediaType.anime,
        titles: MediaTitles(english: 'Show $id'),
        status: AiringStatus.releasing,
      ),
      ListEntry(id: id, status: status),
    );
    tracker.items = [
      item(1, ListStatus.current),
      item(2, ListStatus.planning),
      item(3, ListStatus.dropped),
    ];
    await container.read(signInProvider('fake').notifier).signIn('t');
    container.listen(releasesProvider, (_, _) {});
    await container.pump();
    expect(work.log, ['cancel']);

    await set(Settings.notify(MediaType.anime), true);
    await set(Settings.notifyEvery, 12.0);
    await set(Settings.notifyWifiOnly, true);
    await container.pump();
    expect(work.log.last, 'every 12 wifi');
    var follows = <Follow>[];
    for (var i = 0; i < 100 && follows.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      follows = await db.select(db.follows).get();
    }
    expect(
      {for (final follow in follows) follow.anilistId: follow.planned},
      {1: false, 2: true},
    );

    final keeper = container.read(releasesProvider.notifier);
    await keeper.resumed();
    expect(notifications.shown, hasLength(1));
    await keeper.resumed(); // Not due again.
    expect(notifications.shown, hasLength(1));
  });

  group('what is new is seen', () {
    Future<void> found(String entry, {String source = 's'}) => db
        .into(db.releases)
        .insert(
          ReleasesCompanion.insert(
            type: MediaType.manga,
            sourceId: source,
            entryId: entry,
            name: entry,
            coverHeaders: const Value('{}'),
            label: 'Chapter 2',
            foundAt: DateTime.now(),
          ),
        );

    setUp(() async {
      await db
          .into(db.links)
          .insert(
            LinksCompanion.insert(
              sourceId: 's',
              entryId: 'linked',
              type: MediaType.manga,
              anilistId: 7,
              chosenAt: DateTime.now(),
            ),
          );
      await found('linked');
      await found('7', source: catalogueId);
      await found('other');
      await db
          .into(db.notices)
          .insert(
            NoticesCompanion.insert(
              id: 'anilist:1',
              kind: 'media',
              title: '',
              body: '',
              mediaType: const Value(MediaType.manga),
              mediaId: const Value(7),
              at: DateTime.now(),
            ),
          );
    });

    Future<int> unseen() async =>
        (await (db.select(
          db.releases,
        )..where((t) => t.seen.not())).get()).length +
        (await (db.select(
          db.notices,
        )..where((t) => t.seen.not())).get()).length;

    test('one title at a time, wherever it was found', () async {
      final keeper = container.read(releasesProvider.notifier);
      await keeper.markTitleSeen((
        sourceId: 's',
        entryId: 'nothing',
        type: MediaType.manga,
      ));
      expect(await unseen(), 4);
      expect(notifications.cleared, isEmpty);
      await keeper.markTitleSeen((
        sourceId: 's',
        entryId: 'linked',
        type: MediaType.manga,
      ));
      expect(await unseen(), 1);
      expect(notifications.cleared.single, ['linked', '7', 'anilist:1']);
      // The last one takes everything along.
      await keeper.markTitleSeen((
        sourceId: 's',
        entryId: 'other',
        type: MediaType.manga,
      ));
      expect((await unseen(), notifications.cleared.last), (0, null));
    });

    test('from the page of the catalogue as well', () async {
      await container.read(releasesProvider.notifier).markTitleSeen((
        sourceId: catalogueId,
        entryId: '7',
        type: MediaType.manga,
      ));
      expect(await unseen(), 1);
    });

    test('all together', () async {
      await container.read(releasesProvider.notifier).markAllSeen();
      expect(await unseen(), 0);
      expect(notifications.cleared, [null]);
    });
  });

  test('notifications lead to the title', () {
    NewUnit unit(String source, String entry) => NewUnit(
      id: 1,
      type: MediaType.manga,
      sourceId: source,
      entryId: entry,
      name: '',
      coverHeaders: '{}',
      label: '',
      foundAt: DateTime.now(),
      seen: false,
    );
    for (final (source, entry) in [
      (catalogueId, '12'),
      ('some.site', '/manga/a|b?c=1 2'),
    ]) {
      final new_ = unit(source, entry);
      expect(notificationRoute(payloadOf(new_)), newUnitRoute(new_));
    }
    expect(notificationRoute(newPayload), '/new?show=latest');
    expect(notificationRoute('media|manga|x'), '/new');
  });
}
