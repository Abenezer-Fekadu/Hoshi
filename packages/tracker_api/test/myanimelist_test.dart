import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:practice_site/practice_site.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

const _client = '0123456789abcdef0123456789abcdef';
final _secret = 's' * 64;

MyAnimeList answering(
  Object? body, {
  int status = 200,
  void Function(http.Request request)? onRequest,
}) {
  final client = MockClient((request) async {
    onRequest?.call(request);
    return http.Response(jsonEncode(body), status);
  });
  return MyAnimeList(client, AniList(client));
}

Matcher fails({bool signedOut = false, bool temporary = false}) => throwsA(
  isA<TrackerException>()
      .having((e) => e.signedOut, 'signedOut', signedOut)
      .having((e) => e.temporary, 'temporary', temporary),
);

void main() {
  group('with the stand-in', () {
    late HttpServer server;
    late MyAnimeList mal;
    late String token;
    late Account account;
    late Credentials credentials;

    setUp(() async {
      final root = Directory.current.path.split('/packages/').first;
      server = await servePracticeSite(
        contentDir: '$root/tools/practice_site/content',
      );
      final site = 'http://localhost:${server.port}';
      final client = http.Client();
      mal = MyAnimeList(
        client,
        AniList(client, endpoint: Uri.parse('$site/anilist')),
        api: Uri.parse('$site/myanimelist/v2'),
        signInPage: Uri.parse('$site/myanimelist/oauth2'),
      );
      final page = await http.get(mal.signInUrl(_client, _secret));
      final link = RegExp('href="([^"]+)"').firstMatch(page.body)![1]!;
      credentials = await mal.signIn(_client, link, _secret);
      token = credentials.token;
      account = await mal.account(token);
    });
    tearDown(() => server.close(force: true));

    test('signs in, and renews without asking', () async {
      expect(account.name, 'Practice MAL');
      expect(credentials.isOver(DateTime.now()), isFalse);
      final renewed = await mal.renew(_client, credentials);
      expect(renewed.token, isNot(token));
      await expectLater(mal.account(token), fails(signedOut: true));
      expect((await mal.account(renewed.token)).id, account.id);
    });

    test('a code is worthless without the secret', () async {
      final page = await http.get(mal.signInUrl(_client, _secret));
      final link = RegExp('href="([^"]+)"').firstMatch(page.body)![1]!;
      await expectLater(
        mal.signIn(_client, link, 'x' * 64),
        fails(signedOut: true),
      );
    });

    test('lists titles as the catalogue describes them', () async {
      final anime = await mal.list(token, account, MediaType.anime);
      expect([for (final i in anime) i.media.ids.mal], [5, 2, 1]);
      expect(anime.first.media.ids.anilist, 5);
      expect(anime.first.entry.status, ListStatus.completed);
      // The same number is another title among manga.
      final manga = await mal.list(token, account, MediaType.manga);
      expect([for (final i in manga) i.media.ids.anilist], [107, 101]);
      expect(manga.first.entry.status, ListStatus.paused);
    });

    test('changes and removes', () async {
      final saved = await mal.save(
        token,
        MediaType.manga,
        3,
        ListChange(
          status: ListStatus.repeating,
          progress: 2,
          volumes: 1,
          score: 84,
          repeats: 1,
          startedOn: (date: DateTime(2026, 3, 7)),
          notes: 'Good',
        ),
      );
      expect(saved.status, ListStatus.repeating);
      expect((saved.progress, saved.volumes, saved.repeats), (2, 1, 1));
      expect(saved.score, 80);
      expect(saved.startedOn, DateTime(2026, 3, 7));
      expect(saved.notes, 'Good');

      final (:entry, :unitCount) = await mal.state(token, MediaType.manga, 3);
      expect(entry?.progress, 2);
      expect(unitCount, 3);
      expect((await mal.state(token, MediaType.anime, 3)).entry, isNull);

      final done = await mal.save(
        token,
        MediaType.manga,
        3,
        const ListChange(status: ListStatus.completed, startedOn: (date: null)),
      );
      expect(done.status, ListStatus.completed);
      expect(done.startedOn, isNull);
      expect(done.score, 80);

      await mal.remove(token, MediaType.manga, 3);
      expect((await mal.state(token, MediaType.manga, 3)).entry, isNull);
      // Once more does no harm.
      await mal.remove(token, MediaType.manga, 3);
    });
  });

  test('sends only what changes, and never drops a low score', () async {
    final sent = <Map<String, String>>[];
    final mal = answering(
      {'status': 'watching', 'num_episodes_watched': 4},
      onRequest: (request) {
        if (request.method == 'PATCH') sent.add(request.bodyFields);
      },
    );
    await mal.save('t', MediaType.anime, 1, const ListChange(progress: 4));
    await mal.save('t', MediaType.anime, 1, const ListChange(score: 3));
    expect(sent, [
      {'num_watched_episodes': '4'},
      {'score': '1'},
    ]);
  });

  test('says what went wrong', () async {
    Future<TrackedState> ask(int status) =>
        answering({}, status: status).state('t', MediaType.anime, 1);
    await expectLater(ask(401), fails(signedOut: true));
    await expectLater(ask(403), fails(temporary: true));
    await expectLater(ask(503), fails(temporary: true));
    await expectLater(ask(404), fails());
  });

  test('a wrong client ID does not count as a wrong code', () async {
    final mal = answering({'error': 'invalid_client'}, status: 401);
    await expectLater(mal.signIn(_client, 'code', _secret), fails());
  });

  test('knows its client IDs', () {
    final mal = answering({});
    expect(mal.isClientId(_client), isTrue);
    expect(mal.isClientId('12345'), isFalse);
  });
}
