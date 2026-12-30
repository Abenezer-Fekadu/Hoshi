import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/title_extras.dart';
import 'package:hoshi/features/media/about_title.dart';
import 'package:hoshi/features/media/title_extras.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

CatalogMedia _media(int id) => CatalogMedia(
  ids: MediaIds(anilist: id, mal: id),
  type: MediaType.anime,
  titles: MediaTitles(english: 'Season $id'),
);

void main() {
  test('reads songs the way people write them', () {
    void reads(String text, String name, String? artist, String? episodes) {
      final song = ThemeSong.parse(text);
      expect(
        (song.name, song.artist, song.episodes),
        (name, artist, episodes),
        reason: text,
      );
    }

    reads(
      '1: "Guren no Yumiya (紅蓮の弓矢)" by Linked Horizon (eps 1-13)',
      'Guren no Yumiya (紅蓮の弓矢)',
      'Linked Horizon',
      '1-13',
    );
    reads('"Lamp" by A "B" C (ep 4)', 'Lamp" by A "B', 'C', '4');
    reads('"Row"', 'Row', null, null);
    reads('No quotes at all', 'No quotes at all', null, null);
  });

  test('asks Jikan and says when it is silent', () async {
    final asked = <String>[];
    var status = 200;
    final service = TitleExtrasService(
      MockClient((request) async {
        asked.add(request.url.path);
        return http.Response(
          '{"data": [{"title": "A", "url": "https://x.com/1", '
          '"date": "2026-01-02T00:00:00+00:00", "excerpt": "b\\n c", '
          '"images": {"jpg": {"image_url": "https://x.com/1.jpg"}}}, '
          '{"title": "No link", "url": "ftp://x"}]}',
          status,
        );
      }),
      Uri.parse('https://jikan.test/v4'),
    );
    final news = await service.news(MediaType.manga, 7);
    expect(asked, ['/v4/manga/7/news']);
    expect(news.single.text, 'b c');
    expect('${news.single.picture!.url}', 'https://x.com/1.jpg');
    status = 504;
    await expectLater(service.songs(7), throwsA(isA<TrackerException>()));
  });

  testWidgets('parts of the page open, ask then, and stay open', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    final asked = <String>[];
    final details = CatalogDetails(
      media: _media(2),
      related: [
        RelatedMedia('Prequel', _media(1)),
        RelatedMedia('Sequel', _media(3)),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          secretStoreProvider.overrideWithValue(MemorySecrets()),
          trackersProvider.overrideWithValue([FakeTracker()]),
          seriesProvider.overrideWith((ref, id) {
            asked.add('series $id');
            return [
              for (var i = 1; i <= 3; i++)
                SeriesPart(
                  _media(i),
                  startsOn: PartialDate(year: 2020 + i),
                  isMain: i != 3,
                ),
            ];
          }),
          themeSongsProvider.overrideWith((ref, id) {
            asked.add('songs $id');
            return (
              openings: const [ThemeSong('Lamp', artist: 'B', episodes: '4')],
              endings: const <ThemeSong>[],
            );
          }),
          titleNewsProvider.overrideWith((ref, _) => const []),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SeasonButtons(details)),
                AboutTitle(details),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, isEmpty);
    expect(find.text('Prequel'), findsWidgets);
    expect(find.text('Openings'), findsNothing);

    await tester.tap(find.text('Watch order'));
    await tester.tap(find.text('Openings and endings'));
    await tester.pumpAndSettle();
    expect(asked, unorderedEquals(['series 2', 'songs 2']));
    expect(find.text('You are here'), findsOneWidget);
    expect(find.textContaining('Side story · 2023'), findsOneWidget);
    expect(find.text('B · Episode 4'), findsOneWidget);
    expect(find.text('Endings'), findsNothing);

    await tester.tap(find.text('Openings and endings'));
    await tester.tap(find.text('Recent news'));
    await tester.pumpAndSettle();
    expect(find.text('Openings'), findsNothing);
    expect(find.text('MyAnimeList has not written about it.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(hours: 2));
    await database.close();
  });
}
