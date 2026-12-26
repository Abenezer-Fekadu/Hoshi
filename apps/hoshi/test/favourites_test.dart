import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/backup/backup_service.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/net/offline.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/favourites.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late FakeKeeper tracker;
  late ProviderContainer container;
  late FavouriteSync sync;
  final one = favouriteMedia(MediaType.anime, 1);
  final two = favouritePerson(PersonKind.staff, 2);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tracker = FakeKeeper();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        trackersProvider.overrideWithValue([tracker]),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
        offlineProvider.overrideWithValue(Offline.no),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    sync = container.read(favouriteSyncProvider);
  });

  Future<void> signIn() async {
    await container.read(signInProvider('fake').future);
    await container.read(signInProvider('fake').notifier).signIn('t');
  }

  Future<void> love(FavouriteKey key, [bool on = true]) =>
      sync.set(key, isFavourite: on, name: 'Here ${key.id}');

  Future<Map<int, FavouriteState>> stored() async => {
    for (final row in await db.select(db.favourites).get()) row.id: row.state,
  };

  test('stay on the device without an account', () async {
    await love(one);
    await love(two);
    await love(two, false);
    await sync.pull(force: true);
    expect(await stored(), {1: FavouriteState.here});
    expect(tracker.asked, isEmpty);
  });

  test('are sent, and later when that fails', () async {
    await signIn();
    await love(one);
    await sync.send();
    expect(tracker.asked, ['+1']);
    expect(await stored(), {1: FavouriteState.there});

    tracker.failure = const TrackerException('Away', temporary: true);
    await love(one, false);
    await love(two);
    await sync.send();
    expect(await stored(), {
      1: FavouriteState.removing,
      2: FavouriteState.adding,
    });
    // One on its way out is not shown.
    container.listen(favouritesProvider, (_, _) {});
    expect((await container.read(favouritesProvider.future)).map((f) => f.id), [
      2,
    ]);
    tracker.failure = null;
    await sync.send();
    expect(tracker.loved, [two].map((key) => (key.kind, key.id)));
    expect(await stored(), {2: FavouriteState.there});
  });

  test('come from the service without losing those of the device', () async {
    await love(one);
    await signIn();
    tracker.loved.addAll([
      (FavouriteKind.manga, 5),
      (FavouriteKind.character, 6),
    ]);
    await sync.pull();
    expect(await stored(), {
      1: FavouriteState.here,
      5: FavouriteState.there,
      6: FavouriteState.there,
    });
    tracker.loved.removeLast();
    await sync.pull(); // Not again so soon.
    expect(await stored(), hasLength(3));
    await sync.pull(force: true);
    expect((await stored()).keys, unorderedEquals([1, 5]));

    await sync.shareAll();
    expect(tracker.asked, ['+1']);
    expect((await stored())[1], FavouriteState.there);
  });

  test('stay private when the person wants that', () async {
    await signIn();
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.shareFavourites, false);
    await love(one);
    await sync.send();
    expect(tracker.asked, isEmpty);
    expect(await stored(), {1: FavouriteState.here});
  });

  test('of an account go with it', () async {
    await love(one);
    await signIn();
    tracker.loved.add((FavouriteKind.manga, 5));
    await sync.pull();
    tracker.failure = const TrackerException('Away', temporary: true);
    await love(two);
    await sync.send();
    await container.read(signInProvider('fake').notifier).signOut();
    expect(await stored(), {1: FavouriteState.here, 2: FavouriteState.here});
  });

  test('are part of a backup', () async {
    await love(one);
    final to = AppDatabase(NativeDatabase.memory());
    addTearDown(to.close);
    final service = BackupService(to);
    await service.restore(
      service.read(utf8.encode(await BackupService(db).create())),
    );
    final row = await to.select(to.favourites).getSingle();
    expect((row.id, row.name, row.state), (1, 'Here 1', FavouriteState.here));
  });
}
