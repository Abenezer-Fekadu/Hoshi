import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/backup/backup_service.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/core/tracking/device_list.dart';
import 'package:hoshi/core/tracking/links.dart';
import 'package:hoshi/core/tracking/list_transfer.dart';
import 'package:hoshi/core/tracking/my_list.dart';
import 'package:hoshi/core/tracking/progress_sync.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

final _media = CatalogMedia(
  ids: const MediaIds(anilist: 7, mal: 70),
  type: MediaType.anime,
  titles: const MediaTitles(english: 'Seven', synonyms: ['7']),
  cover: RemoteFile(Uri.parse('https://example.com/7.jpg')),
  status: AiringStatus.releasing,
  unitCount: 12,
  genres: const ['Action'],
  next: NextEpisode(13, DateTime(2030)),
);

class _Catalogue implements Catalogue {
  var away = false;
  var asked = 0;

  @override
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids) async {
    asked++;
    if (away) throw const TrackerException('Offline', temporary: true);
    return [if (ids.contains(7)) _media];
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late FakeTracker tracker;
  late _Catalogue catalogue;
  late ProviderContainer container;

  ProviderContainer start() {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
        trackersProvider.overrideWithValue([tracker]),
        catalogueProvider.overrideWithValue(catalogue),
      ],
    );
    addTearDown(container.dispose);
    container.listen(myListProvider(MediaType.anime), (_, _) {});
    return container;
  }

  Future<List<ListItem>> list() async {
    await container.read(signInProvider('fake').future);
    await container.pump();
    final list = await container.read(myListProvider(MediaType.anime).future);
    return list!;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    tracker = FakeTracker();
    catalogue = _Catalogue();
    container = start();
  });

  Future<void> save(ListChange change) async {
    await list();
    await container
        .read(myListProvider(MediaType.anime).notifier)
        .save(_media, change);
  }

  test('without an account the list is on this device', () async {
    expect(await list(), isEmpty);
    expect(container.read(mainTrackerProvider), isA<DeviceList>());
    await save(
      const ListChange(status: ListStatus.current, progress: 3, score: 80),
    );
    await save(const ListChange(progress: 4));

    // It is there at the next start, also without a connection.
    container.dispose();
    catalogue.away = true;
    container = start();
    final ListItem(:media, :entry) = (await list()).single;
    expect(
      (entry.status, entry.progress, entry.score),
      (ListStatus.current, 4, 80),
    );
    expect(mediaToJson(media), mediaToJson(_media));
    expect(catalogue.asked, 0);
    expect(tracker.saves, 0);

    await container
        .read(myListProvider(MediaType.anime).notifier)
        .remove((await list()).single);
    expect(await list(), isEmpty);
    expect(await container.read(deviceListProvider).isEmpty, isTrue);
  });

  test('what is watched counts on it, and can be taken back', () async {
    const key = (sourceId: 's', entryId: 'e', type: MediaType.anime);
    await list();
    await container.read(linkRepositoryProvider).set(key, _media.ids);
    final sync = container.read(progressSyncProvider);
    await sync.finished(
      key,
      const MediaUnit(id: 'u2', title: 'Two', number: 2),
    );
    expect(await sync.watchPending().first, 0);
    expect((await list()).single.entry.progress, 2);
    expect((await list()).single.media.ids.mal, 70);
    await sync.takeBack(key, 2, seen: 2);
    expect(await list(), isEmpty);
  });

  test('it can be taken along to an account', () async {
    await save(const ListChange(status: ListStatus.current, progress: 5));
    await container.read(signInProvider('fake').notifier).signIn('token');
    await container.pump();
    expect(container.read(mainTrackerProvider), tracker);
    final transfer = container.read(listTransferProvider.notifier);
    final plan = await transfer.planCopy(
      container.read(deviceListProvider),
      tracker,
    );
    expect(plan.added, 1);
    await transfer.run(plan);
    expect(tracker.progress, {7: 5});

    // From now on everything goes there.
    await save(const ListChange(progress: 6));
    expect(tracker.progress, {7: 6});
    await container.read(signInProvider('fake').notifier).signOut();
    await container.pump();
    expect((await list()).single.entry.progress, 5);
  });

  test('a backup has it, and the newer one stays', () async {
    await save(const ListChange(status: ListStatus.current, progress: 5));
    final service = container.read(backupServiceProvider);
    final old = service.read((await service.create()).codeUnits);
    expect(old.titles, 1);
    await (db.delete(db.listedTitles)).go();
    await service.restore(old);
    final row = await db.select(db.listedTitles).getSingle();
    expect(row.progress, 5);
    await db
        .update(db.listedTitles)
        .replace(
          row.copyWith(
            progress: 9,
            updatedAt: row.updatedAt.add(const Duration(hours: 1)),
          ),
        );
    await service.restore(old);
    expect((await db.select(db.listedTitles).getSingle()).progress, 9);
  });
}
