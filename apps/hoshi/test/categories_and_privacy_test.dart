import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/category_repository.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/home_sections.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/tracking/list_order.dart';
import 'package:hoshi/features/extensions/extension_providers.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

void main() {
  late AppDatabase database;
  setUp(() => database = AppDatabase(NativeDatabase.memory()));
  tearDown(() => database.close());

  test('categories can be arranged, renamed and deleted', () async {
    final categories = CategoryRepository(database);
    final a = await categories.create('A');
    final b = await categories.create('B');
    expect(await categories.create(' a '), a, reason: 'the same name');

    await categories.reorder([b, a]);
    await categories.rename(a, 'Later');
    expect((await categories.watchAll().first).map((c) => c.name), [
      'B',
      'Later',
    ]);

    await categories.put(catalogueMember(7), a, inside: true);
    await categories.put(catalogueMember(7), b, inside: true);
    await categories.put(catalogueMember(7), b, inside: false);
    expect(await categories.watchMembers().first, {
      a: {catalogueMember(7)},
    });
    await categories.delete(a);
    expect(await categories.watchMembers().first, isEmpty);
  });

  test('incognito mode remembers only what is asked for', () async {
    var private = true;
    final finished = <String>[];
    final library = LibraryRepository(
      database,
      isPrivate: (_) => private,
      onFinished: (_, unit) => finished.add(unit.id),
    );
    const key = (sourceId: 's', entryId: '/a', type: MediaType.manga);
    Future<void> read(String unit, {bool asked = false}) =>
        library.saveProgress(
          key: key,
          entry: const MediaEntry(id: '/a', type: MediaType.manga, title: 'A'),
          unit: MediaUnit(id: unit, title: unit),
          position: 5,
          total: 5,
          completed: true,
          asked: asked,
        );

    await read('1');
    expect(await library.watchHistory().first, isEmpty);
    expect(finished, isEmpty);
    await read('2', asked: true);
    private = false;
    await read('3');
    expect(finished, ['2', '3']);
  });

  test('settings that make no sense fall back', () {
    const preferences = AppPreferences({
      'accent': 'mauve',
      'pureBlack': 'maybe',
      'player.speed': '40',
    });
    expect(preferences.get(Settings.accent), Settings.accent.fallback);
    expect(preferences.get(Settings.pureBlack), isFalse);
    expect(preferences.get(Settings.speed), 1);
  });

  test('Home keeps its order when lists come and go', () {
    final sections = [
      HomeSection.unfinished,
      HomeSection.status(ListStatus.current),
      HomeSection.own(3, 'Weekend'),
      HomeSection.saved,
    ];
    String ids(List<HomePart> parts) =>
        [for (final part in parts) '${part.section.id}:${part.shown}']
            .join(' ');
    expect(
      ids(arrange(const [], sections)),
      'continue:true current:true list-3:true saved:true',
    );
    // Of a list that is gone, one that is hidden, and one that is new.
    final saved = Settings.homeParts.decode('saved,list-9,-current,continue');
    expect(
      ids(arrange(saved, sections)),
      'saved:true current:false list-3:true continue:true',
    );
    expect(Settings.homeParts.encode(saved), 'saved,list-9,-current,continue');
    // One made at the service begins hidden, whatever its name has in it.
    final custom = HomeSection.custom('-Rainy, days/日');
    final parts = arrange(const [], [HomeSection.saved, custom]);
    expect([for (final part in parts) part.shown], [true, false]);
    final kept = Settings.homeParts.decode(
      Settings.homeParts.encode([(id: custom.id, shown: true)]),
    );
    expect(kept, [(id: custom.id, shown: true)]);
    expect(Uri.encodeComponent(custom.id).replaceAll('%3D', '='), custom.id);
  });

  test('lists can be put in another order', () {
    ListItem item(String name, int score, int progress, int? total) => ListItem(
      CatalogMedia(
        ids: const MediaIds(anilist: 1),
        type: MediaType.manga,
        titles: MediaTitles(english: name),
        unitCount: total,
      ),
      ListEntry(
        id: 1,
        status: ListStatus.current,
        progress: progress,
        score: score,
      ),
    );
    final items = [
      item('b', 90, 1, 3),
      item('C', 0, 9, null),
      item('a', 90, 0, 12),
    ];
    String names(ListOrder order) => inOrder(
      order,
      items,
      (media) => media.titles.english!,
    ).map((i) => i.media.titles.english).join();
    expect(names(ListOrder.changed), 'bCa');
    expect(names(ListOrder.title), 'abC');
    expect(names(ListOrder.score), 'abC');
    expect(names(ListOrder.unseen), 'abC');
  });

  test('an update that wants more sites is not installed quietly', () {
    SourceManifest manifest(List<String> hosts) => SourceManifest.fromJson({
      'id': 'x',
      'name': 'X',
      'version': 1,
      'apiVersion': 1,
      'language': 'en',
      'types': ['anime'],
      'hosts': hosts,
    });
    final now = manifest(['a.com', 'b.com']);
    expect(isQuietUpdate(now, manifest(['a.com'])), isTrue);
    expect(isQuietUpdate(now, manifest(['a.com', 'c.com'])), isFalse);
  });
}
