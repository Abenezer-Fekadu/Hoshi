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
    final exported = ListTransfer.fileOf(
      MediaType.anime,
      await transfer.exportable(first),
    );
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

  test('sends only what was chosen', () async {
    ListItem scored(int id, ListStatus status, int progress, int score) =>
        ListItem(
          _media(id, mal: id),
          ListEntry(id: id, status: status, progress: progress, score: score),
        );
    first.items = [
      scored(1, ListStatus.current, 3, 80),
      scored(2, ListStatus.planning, 0, 0),
      scored(3, ListStatus.current, 2, 60),
      scored(4, ListStatus.current, 5, 0),
    ];
    second.items = [_item(3, 7)];
    final plan = await transfer.planCopy(first, second);
    List<int> ids(TransferChoices choices) => [
      for (final item in plan.choosing(choices).items) item.id,
    ];
    const all = TransferChoices();
    expect(ids(all), [1, 2, 3, 4]);
    expect(ids(all.copyWith(types: {MediaType.manga})), isEmpty);
    expect(ids(all.copyWith(statuses: {ListStatus.planning})), [2]);
    expect(ids(all.copyWith(clash: Clash.skip)), [1, 2, 4]);
    expect(
      ids(all.copyWith(without: {(MediaType.anime, 1), (MediaType.anime, 4)})),
      [2, 3],
    );
    // Without a place, only what is there already can get something.
    expect(ids(all.copyWith(fields: {ListField.score})), [3]);
    expect(ids(all.copyWith(fields: {ListField.notes})), isEmpty);

    final further = plan.choosing(all).items[2];
    expect(plan.changeOf(further.from, further.to)!.progress, isNull);
    await transfer.run(
      plan.choosing(
        all.copyWith(
          clash: Clash.overwrite,
          fields: {ListField.place},
          without: {(MediaType.anime, 1), (MediaType.anime, 2)},
        ),
      ),
    );
    expect(second.progress, {3: 2, 4: 5});
    expect(second.lastChange!.score, isNull);
  });

  test('a file holds only what was chosen', () async {
    first.items = [_item(1, 3, mal: 11), _item(2, 3, mal: 12, isPrivate: true)];
    final items = await transfer.exportable(first);
    int count(TransferChoices choices) =>
        ListTransfer.fileOf(MediaType.anime, items, choices).file.titles.length;
    expect(count(const TransferChoices()), 1);
    expect(count(const TransferChoices(private: true)), 2);
    expect(count(const TransferChoices(statuses: {})), 0);
  });
}
