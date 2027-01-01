import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:practice_site/practice_site.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

/// Answers every request with [body].
AniList answering(
  Object? body, {
  int status = 200,
  Map<String, String>? headers,
}) => AniList(
  MockClient(
    (_) async => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json', ...?headers},
    ),
  ),
);

Matcher failsWith(String message) => throwsA(
  isA<TrackerException>().having(
    (e) => e.message,
    'message',
    contains(message),
  ),
);

void main() {
  group('with the stand-in', () {
    late HttpServer server;
    late AniList anilist;
    const token = 'practice-token';

    setUp(() async {
      final root = Directory.current.path.split('/packages/').first;
      server = await servePracticeSite(
        contentDir: '$root/tools/practice_site/content',
      );
      anilist = AniList(
        http.Client(),
        endpoint: Uri.parse('http://localhost:${server.port}/anilist'),
      );
    });
    tearDown(() => server.close(force: true));

    test('keeps favourites', () async {
      Future<List<String>> names(FavouriteKind kind) async => [
        for (final one in await anilist.favourites(token))
          if (one.kind == kind) '${one.id}',
      ];
      expect(await names(FavouriteKind.anime), ['3', '1']);
      expect(await names(FavouriteKind.staff), ['263']);
      Future<void> love(FavouriteKind kind, int id, bool on) =>
          anilist.setFavourite(token, kind, id, isFavourite: on);
      await love(FavouriteKind.anime, 5, true);
      await love(FavouriteKind.anime, 5, true); // Not turned around again.
      await love(FavouriteKind.anime, 3, false);
      await love(FavouriteKind.character, 1, false);
      expect(await names(FavouriteKind.anime), ['5', '1']);
      expect(await names(FavouriteKind.character), isEmpty);
    });

    test('puts a story in order', () async {
      Future<List<(int, bool)>> parts(int id) async => [
        for (final part in await anilist.series(id))
          (part.media.ids.anilist, part.isMain),
      ];
      const story = [(1, true), (2, true), (3, false)];
      expect(await parts(1), story);
      // From the side story as well.
      expect(await parts(3), story);
      final first = (await anilist.series(1)).first;
      expect('${first.startsOn}', '4 February 2026');
    });

    test('filters what it finds', () async {
      final all = (await anilist.search('', MediaType.anime, 1)).media;
      Future<List<CatalogMedia>> with_(
        SearchFilters filters, {
        List<int> without = const [],
      }) async => (await anilist.search(
        '',
        MediaType.anime,
        1,
        filters: filters,
        without: without,
      )).media;

      final genre = all.first.genres.first;
      final wanted = await with_(SearchFilters(genres: {genre}));
      final unwanted = await with_(SearchFilters(withoutGenres: {genre}));
      expect(wanted, isNotEmpty);
      expect(wanted.every((m) => m.genres.contains(genre)), isTrue);
      expect(unwanted.any((m) => m.genres.contains(genre)), isFalse);
      expect(wanted.length + unwanted.length, all.length);

      final scores = [
        for (final media in await with_(
          const SearchFilters(minScore: 75, order: SearchOrder.score),
        ))
          media.score!,
      ];
      expect(scores, isNotEmpty);
      expect(scores.last, greaterThanOrEqualTo(75));
      expect(scores, [...scores]..sort((a, b) => b - a));

      expect(
        await with_(
          const SearchFilters(),
          without: [for (final media in all.skip(1)) media.ids.anilist],
        ),
        hasLength(1),
      );
      expect(await with_(const SearchFilters(toYear: 2025)), isEmpty);
      expect((await anilist.tags()).map((t) => t.name), contains('Pirates'));
      expect((await anilist.tags()).first.group, 'Theme');
    });

    test('finds, lists, changes and removes', () async {
      final shelves = await anilist.shelves(MediaType.anime);
      expect(shelves.keys, Shelf.of(MediaType.anime));
      expect(shelves[Shelf.trending], isNotEmpty);

      final found = await anilist.search('copperwing', MediaType.anime, 1);
      final id = found.media.single.ids.anilist;
      final details = await anilist.details(id);
      expect(details.media.unitCount, 3);
      expect(
        details.related.first.relation,
        isIn(['Sequel', 'Prequel', 'Parent']),
      );

      expect(details.trailer?.site, 'YouTube');
      expect(details.studios, hasLength(1));
      expect(details.season, 'Fall 2026');
      expect(
        '${details.startedOn}, ${details.endedOn}',
        '3 October 2026, December 2026',
      );
      expect(details.rankings.first, endsWith('most popular all time'));
      expect(details.scores, hasLength(10));
      expect(details.audience[ListStatus.paused], greaterThan(0));
      expect(details.tags.where((tag) => tag.isSpoiler), hasLength(1));

      final account = await anilist.account(token);
      Future<ListEntry?> entry() async => (await anilist.list(
        token,
        account,
        MediaType.anime,
      )).where((item) => item.media.ids.anilist == id).firstOrNull?.entry;
      final before = (await entry())!;
      final day = DateTime(2026, 4, 9);
      await anilist.save(
        token,
        MediaType.anime,
        id,
        ListChange(
          score: 80,
          repeats: 2,
          startedOn: (date: day),
          notes: 'With Mika',
          isPrivate: true,
        ),
      );
      final after = (await entry())!;
      expect((after.score, after.progress), (80, before.progress));
      expect((after.repeats, after.startedOn), (2, day));
      expect((after.notes, after.isPrivate), ('With Mika', true));

      await anilist.save(
        token,
        MediaType.anime,
        id,
        const ListChange(startedOn: (date: null), notes: ''),
      );
      final cleared = (await entry())!;
      expect((cleared.startedOn, cleared.notes), (null, ''));
      expect((cleared.score, cleared.repeats), (80, 2));
      await anilist.remove(token, MediaType.anime, after.id);
      expect(await entry(), isNull);
      expect((await anilist.state(token, MediaType.anime, id)).entry, isNull);
    });

    test('knows the characters and who is behind them', () async {
      final first = await anilist.characters(1, 1);
      final second = await anilist.characters(1, 2);
      expect((first.hasNextPage, second.hasNextPage), (true, false));
      final credit = first.credits.first;
      expect(credit.role, 'Main');

      final character = await anilist.person(
        PersonKind.character,
        credit.person.id,
      );
      expect(character.person.name, credit.person.name);
      expect(
        character.description,
        'Height: 158 cm\n\nA friend of Yuki who never gives up.',
      );
      expect(character.facts, {
        'Birthday': '6 August',
        'Age': '17',
        'Gender': 'Female',
        'Blood type': 'A',
      });
      expect(character.voices.map((v) => v.role), ['Japanese', 'German']);

      final voice = await anilist.person(PersonKind.staff, credit.voice!.id);
      expect(voice.facts['Active'], 'Since 2004');
      expect(voice.roles.first.person.name, credit.person.name);
      expect(voice.titles.single.relation, 'Director, Storyboard');
    });

    test('says when the sign-in is not accepted', () async {
      await expectLater(
        anilist.account('old'),
        throwsA(isA<TrackerException>().having((e) => e.signedOut, '', true)),
      );
    });
  });

  test('stops asking when told to wait', () async {
    var requests = 0;
    final anilist = AniList(
      MockClient((_) async {
        requests++;
        return http.Response('{}', 429, headers: {'retry-after': '30'});
      }),
    );
    await expectLater(anilist.details(1), failsWith('30 seconds'));
    await expectLater(anilist.details(1), failsWith('seconds'));
    expect(requests, 1);
  });

  test('never throws anything but its own exception', () async {
    await expectLater(answering('?').details(1), failsWith('understand'));
    await expectLater(
      answering({
        'data': {
          'Media': {'type': 'ANIME'},
        },
      }).details(1),
      failsWith('understand'),
    );
    await expectLater(
      answering({
        'data': null,
        'errors': [
          {'message': 'Not Found.', 'status': 404},
        ],
      }, status: 404).details(1),
      failsWith('does not have'),
    );
    await expectLater(
      AniList(MockClient((_) => throw http.ClientException('x'))).details(1),
      failsWith('connection'),
    );
  });

  test('knows the episodes, also of a season that is counted on', () async {
    Future<EpisodeStills> ask(int episodes, List<String> titles) => answering({
      'data': {
        'Media': {
          'episodes': episodes,
          'duration': 24,
          'streamingEpisodes': [
            for (final title in titles)
              {'title': title, 'thumbnail': 'https://a.b/x.jpg'},
          ],
        },
      },
    }).episodes(1);
    final found = await ask(12, [
      'Episode 2 - It Had: Magic',
      'Episode 1',
      'Trailer',
    ]);
    expect(found.minutes, 24);
    expect(found.episodes.map((e) => (e.number, e.title)), [
      (1, null),
      (2, 'It Had: Magic'),
    ]);
    expect(found.episodes.first.image, isNotNull);
    final second = await ask(2, ['Episode 13 - A', 'Episode 14 - B']);
    expect(second.episodes.map((e) => e.number), [1, 2]);
    final parts = await ask(24, ['Episode 13 - A', 'Episode 14 - B']);
    expect(parts.episodes.map((e) => e.number), [13, 14]);
  });

  test('tidies descriptions and leaves adult titles out', () async {
    Map<String, Object?> media(int id, {bool adult = false}) => {
      'id': id,
      'type': 'MANGA',
      'title': {'romaji': 'M$id'},
      'isAdult': adult,
    };
    final details = await answering({
      'data': {
        'Media': {
          ...media(1),
          'description':
              'A <i>cat</i> &amp; a dog.<br><br>\nMore.~!They win!~ (Source: X)',
          'chapters': 12,
          'externalLinks': [
            {'site': 'Shop', 'url': 'https://a.com/1', 'language': 'French'},
            {'site': 'Gone', 'url': 'https://b.com', 'isDisabled': true},
            {'site': 'Typo', 'url': 'not a link'},
          ],
          'relations': {
            'edges': [
              {'relationType': 'SIDE_STORY', 'node': media(2)},
              {'relationType': 'OTHER', 'node': media(3, adult: true)},
            ],
          },
          'recommendations': {
            'nodes': [
              {'mediaRecommendation': null},
              {'mediaRecommendation': media(4)},
            ],
          },
        },
      },
    }).details(1);
    expect(details.description, 'A cat & a dog.\n\nMore. (Source: X)');
    expect(details.media.unitCount, 12);
    expect(details.links, [
      (
        name: 'Shop (French)',
        url: Uri.parse('https://a.com/1'),
        streams: false,
      ),
    ]);
    expect(details.related.map((r) => r.relation), ['Side story']);
    expect(details.recommended, hasLength(1));
  });

  test('a list in several parts is put together without repeats', () async {
    Map<String, Object?> entry(int id) => {
      'id': id,
      'status': 'CURRENT',
      'progress': id,
      'score': 0,
      'updatedAt': id,
      'media': {'id': id, 'type': 'ANIME', 'title': <String, Object?>{}},
    };
    final anilist = AniList(
      MockClient((request) async {
        final chunk = jsonDecode(request.body)['variables']['chunk'] as int;
        return http.Response(
          jsonEncode({
            'data': {
              'MediaListCollection': {
                'hasNextChunk': chunk == 1,
                'lists': [
                  {
                    'entries': [entry(1), if (chunk == 2) entry(2)],
                  },
                  {
                    'name': 'Rainy, days',
                    'isCustomList': true,
                    'entries': [entry(1)],
                  },
                ],
              },
            },
          }),
          200,
        );
      }),
    );
    final list = await anilist.list(
      't',
      const Account(id: 1, name: 'x'),
      MediaType.anime,
    );
    expect(list.map((item) => item.entry.id), [2, 1]);
    expect(list.map((item) => item.customLists), [
      isEmpty,
      {'Rainy, days'},
    ]);
  });
}
