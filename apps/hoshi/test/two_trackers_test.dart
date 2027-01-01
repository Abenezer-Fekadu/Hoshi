import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/device_list.dart';
import 'package:hoshi/core/tracking/links.dart';
import 'package:hoshi/core/tracking/my_list.dart';
import 'package:hoshi/core/tracking/other_lists.dart';
import 'package:hoshi/core/tracking/progress_sync.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

const _key = (sourceId: 's', entryId: 'show', type: MediaType.anime);
const _media = CatalogMedia(
  ids: MediaIds(anilist: 7, mal: 7),
  type: MediaType.anime,
  titles: MediaTitles(english: 'Show'),
  unitCount: 12,
);

void main() {
  late FakeTracker first;
  late FakeTracker second;
  late ProviderContainer container;

  setUp(() async {
    first = FakeTracker(id: 'first');
    second = FakeTracker(id: 'second', hasPrivateEntries: false);
    final database = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
        trackersProvider.overrideWithValue([first, second]),
      ],
    );
    addTearDown(database.close);
    addTearDown(container.dispose);
    container.listen(mainTrackerProvider, (_, _) {});
  });

  Future<void> connect(FakeTracker tracker) =>
      container.read(signInProvider(tracker.id).notifier).signIn('token');

  Future<void> save(ListChange change) async {
    await container.read(myListProvider(MediaType.anime).future);
    await container
        .read(myListProvider(MediaType.anime).notifier)
        .save(_media, change);
    await container.read(otherListsProvider).settled;
  }

  Future<int> waiting() =>
      container.read(progressSyncProvider).watchPending().first;

  test('shows the list of whoever is connected, or the one chosen', () async {
    await container.read(signInProvider('first').future);
    await container.read(signInProvider('second').future);
    expect(container.read(mainTrackerProvider), isA<DeviceList>());
    await connect(second);
    expect(container.read(mainTrackerProvider), second);
    await connect(first);
    expect(container.read(mainTrackerProvider), first);

    await container
        .read(preferencesProvider.notifier)
        .set(Settings.mainTracker, 'second');
    expect(container.read(mainTrackerProvider), second);
    await container.read(signInProvider('second').notifier).signOut();
    expect(container.read(mainTrackerProvider), first);
  });

  test('a change by hand reaches both, but sets nothing back', () async {
    await connect(first);
    await connect(second);
    await save(const ListChange(status: ListStatus.current, progress: 3));
    expect((first.progress[7], second.progress[7]), (3, 3));

    second.progress[7] = 9;
    await save(const ListChange(progress: 4));
    expect((first.progress[7], second.progress[7]), (4, 9));
  });

  test('a private title stays where it can be private', () async {
    await connect(first);
    await connect(second);
    first.isPrivate = true;
    await save(const ListChange(status: ListStatus.current, progress: 1));
    expect(second.saves, 0);

    await container.read(linkRepositoryProvider).set(_key, _media.ids);
    await container
        .read(progressSyncProvider)
        .finished(_key, const MediaUnit(id: 'u2', title: 'Two', number: 2));
    expect(first.progress[7], 2);
    expect(second.saves, 0);
    expect(await waiting(), 0);
  });

  test('progress waits for the other service, the rest is reported', () async {
    await connect(first);
    await connect(second);
    second.failure = const TrackerException('Offline', temporary: true);
    await save(const ListChange(status: ListStatus.current, progress: 2));
    expect(await waiting(), 1);
    expect(container.read(trackingNoticeProvider), isNull);

    second.failure = null;
    await container.read(progressSyncProvider).send();
    expect(second.progress[7], 2);

    second.failure = const TrackerException('Offline', temporary: true);
    await save(const ListChange(score: 80));
    expect(container.read(trackingNoticeProvider)?.text, contains('Fake'));
    expect(first.lastChange?.score, 80);
  });

  test('removing takes it off both when they were in step', () async {
    await connect(first);
    await connect(second);
    await save(const ListChange(status: ListStatus.current, progress: 2));
    final notifier = container.read(myListProvider(MediaType.anime).notifier);
    await notifier.remove(
      container.read(myListProvider(MediaType.anime)).value!.single,
    );
    await container.read(otherListsProvider).settled;
    expect(second.progress, isEmpty);
  });

  test('a sign-in that is over is renewed once for all requests', () async {
    first.credentials.addAll([
      Credentials('old', refreshToken: 'r', expiresAt: DateTime(2020)),
      const Credentials('new', refreshToken: 'r2'),
    ]);
    await connect(first);
    final notifier = container.read(signInProvider('first').notifier);
    Future<void> ask() =>
        notifier.withToken((s) => first.state(s.token, MediaType.anime, 1));
    await Future.wait([ask(), ask(), ask()]);
    expect(first.renewals, 1);
    expect(first.tokens, {'new'});

    // It is stored, for the next start.
    final store = container.read(secretStoreProvider);
    expect(await store.read('signIn.first'), contains('"new"'));

    // The next one is refused, so the person has to sign in again.
    first.failure = const TrackerException('Ended', signedOut: true);
    await expectLater(ask(), throwsA(isA<TrackerException>()));
    expect(first.renewals, 2);
    expect(container.read(signInProvider('first')).value, isNull);
  });

  test('what waited in an older version is still sent', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (db) => db.execute('''
          CREATE TABLE links (source_id TEXT NOT NULL, entry_id TEXT NOT NULL,
            type TEXT NOT NULL, anilist_id INTEGER NOT NULL, mal_id INTEGER,
            chosen_at INTEGER NOT NULL, PRIMARY KEY (source_id, entry_id));
          CREATE TABLE pending_updates (tracker_id TEXT NOT NULL,
            media_id INTEGER NOT NULL, progress INTEGER NOT NULL,
            PRIMARY KEY (tracker_id, media_id));
          CREATE TABLE downloads (unit_id TEXT NOT NULL PRIMARY KEY);
          INSERT INTO links VALUES ('s', 'book', 'manga', 30, NULL, 0);
          INSERT INTO pending_updates VALUES ('anilist', 30, 4);
          INSERT INTO pending_updates VALUES ('anilist', 31, 2);
          PRAGMA user_version = 3;
        '''),
      ),
    );
    addTearDown(old.close);
    final rows = await old.select(old.pendingUpdates).get();
    expect(
      {for (final row in rows) (row.type, row.mediaId, row.progress)},
      {(MediaType.manga, 30, 4), (MediaType.anime, 31, 2)},
    );
  });
}
