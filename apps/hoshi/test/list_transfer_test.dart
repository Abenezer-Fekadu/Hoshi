import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/core/tracking/list_transfer.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

CatalogMedia _media(int id, {int? mal}) => CatalogMedia(
  ids: MediaIds(anilist: id, mal: mal),
  type: MediaType.anime,
  titles: MediaTitles(romaji: 'Show $id'),
);

ListItem _item(int id, int progress, {int? mal, bool isPrivate = false}) =>
    ListItem(
      _media(id, mal: mal),
      ListEntry(
        id: id,
        status: ListStatus.current,
        progress: progress,
        isPrivate: isPrivate,
      ),
    );

class _Catalogue implements Catalogue {
  @override
  Future<List<CatalogMedia>> byMalIds(MediaType type, List<int> ids) async => [
    for (final id in ids)
      if (id < 100) _media(id + 1000, mal: id),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeTracker first;
  late FakeTracker second;
  late ProviderContainer container;
  late ListTransfer transfer;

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
        catalogueProvider.overrideWithValue(_Catalogue()),
        transferPauseProvider.overrideWithValue((_) async {}),
      ],
    );
    addTearDown(database.close);
    addTearDown(container.dispose);
    container.listen(listTransferProvider, (_, _) {});
    for (final tracker in [first, second]) {
      await container.read(signInProvider(tracker.id).notifier).signIn('t');
    }
    transfer = container.read(listTransferProvider.notifier);
  });

  test('copies what is missing or behind, and nothing private', () async {
    first.items = [
      _item(1, 3),
      _item(2, 5),
      _item(3, 1),
      _item(4, 1, isPrivate: true),
    ];
    second.items = [_item(2, 2), _item(3, 8)];
    final plan = await transfer.planCopy(first, second);
    expect((plan.added, plan.changed, plan.same), (1, 1, 1));
    expect(plan.private, 1);
    await transfer.run(plan);
    expect(second.progress, {1: 3, 2: 5});
    final state = container.read(listTransferProvider)!;
    expect((state.running, state.done, state.problem), (false, 2, null));
  });

  test('asks again where the list has gaps', () async {
    first.items = [_item(1, 3)];
    second
      ..listHasGaps = true
      ..progress[1] = 9;
    await transfer.run(await transfer.planCopy(first, second));
    expect((second.saves, second.progress[1]), (0, 9));
  });

  test('ends with a message when the service stays away', () async {
    first.items = [_item(1, 3), _item(2, 3)];
    final plan = await transfer.planCopy(first, second);
    second.failure = const TrackerException('Away', temporary: true);
    await transfer.run(plan);
    final state = container.read(listTransferProvider)!;
    expect((state.running, state.done, state.problem), (false, 0, 'Away'));
  });

  test('exports to a file and imports it', () async {
    first.items = [_item(1, 3, mal: 11), _item(2, 4), _item(3, 1, mal: 13)];
    final exported = await transfer.export(first, MediaType.anime);
    expect((exported.unknown, exported.file.titles.length), (1, 2));

    final file = ListTransfer.read(
      gzip.encode(utf8.encode(exported.file.write())),
    );
    second.items = [_item(1011, 3, mal: 11)];
    final plan = await transfer.planImport(file, second);
    expect((plan.added, plan.same), (1, 1));
    await transfer.run(plan);
    expect(second.progress, {1013: 1});
    expect(
      () => ListTransfer.read([1, 2, 3]),
      throwsA(isA<TrackerException>()),
    );
  });
}
