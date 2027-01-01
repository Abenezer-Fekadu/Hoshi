import 'package:http/http.dart' as http;
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../catalogue.dart';
import '../community.dart';
import '../favourites.dart';
import '../media.dart';
import '../notices.dart';
import '../search.dart';
import '../tracker.dart';
import 'client.dart';
import 'parsing.dart';
import 'queries.dart';

/// https://docs.anilist.co
class AniList
    implements Catalogue, Tracker, NoticeBoard, Community, FavouriteKeeper {
  AniList(
    http.Client client, {
    Uri? endpoint,
    Uri? signInPage,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _signInPage =
           signInPage ?? Uri.parse('https://anilist.co/api/v2/oauth/authorize'),
       _client = AniListClient(
         client,
         endpoint ?? Uri.parse('https://graphql.anilist.co'),
       );

  final AniListClient _client;
  final Uri _signInPage;
  final DateTime Function() _now;

  @override
  String get id => 'anilist';

  @override
  String get name => 'AniList';

  /// Half points can be given in every one of AniList's ways to score.
  @override
  int get scoreSteps => 20;

  @override
  bool get hasPrivateEntries => true;

  /// It allows 30 requests a minute. This leaves a few for looking around.
  @override
  Duration get pace => const Duration(milliseconds: 2400);

  @override
  bool get listHasGaps => false;

  @override
  bool isClientId(String text) => int.tryParse(text) != null;

  /// AniList hands out the token directly, so it has no use for a secret.
  @override
  Uri signInUrl(String clientId, String secret) => _signInPage.replace(
    queryParameters: {'client_id': clientId, 'response_type': 'token'},
  );

  @override
  Future<Credentials> signIn(
    String clientId,
    String answer,
    String secret,
  ) async => Credentials(
    Uri.splitQueryString(
          Uri.tryParse(answer)?.fragment ?? '',
        )['access_token'] ??
        answer,
  );

  @override
  Future<Credentials> renew(String clientId, Credentials old) async =>
      throw signInEnded(this);

  @override
  int? idOf(MediaIds ids) => ids.anilist;

  // Catalogue. Sent without a token, so it works however the sign-in is doing.

  @override
  Future<Map<Shelf, List<CatalogMedia>>> shelves(MediaType type) => _client.run(
    shelvesQuery([
      for (final shelf in Shelf.of(type)) (shelf.name, _filter(shelf, type)),
    ]),
    {'type': type.name.toUpperCase()},
    (data) => {
      for (final shelf in Shelf.of(type))
        shelf: parsePage(data[shelf.name]).media,
    },
  );

  @override
  Future<List<Notice>> notices(String token) =>
      _client.run(noticesQuery, const {}, parseNotices, token: token);

  @override
  Future<Profile> profile(String token, {int? id}) => _client.run(
    profileQuery(own: id == null),
    {'id': ?id},
    (data) => parseProfile(data[id == null ? 'Viewer' : 'User']),
    token: token,
  );

  @override
  Future<List<Story>> stories(
    String token, {
    required DateTime since,
    int? of,
  }) => _client.run(
    storiesQuery(of: of != null),
    {'since': since.millisecondsSinceEpoch ~/ 1000, 'user': ?of},
    parseStories,
    token: token,
  );

  @override
  Future<({bool isLiked, int likes})> like(String token, int storyId) =>
      _client.run(likeQuery, {'id': storyId}, (data) {
        final json = asJson(data['ToggleLikeV2'], 'like');
        return (
          isLiked: json['isLiked'] == true,
          likes: json.numberOrNull('likeCount')?.round() ?? 0,
        );
      }, token: token);

  @override
  Future<bool> follow(String token, int id) => _client.run(
    followQuery,
    {'id': id},
    (data) => asJson(data['ToggleFollow'], 'follow')['isFollowing'] == true,
    token: token,
  );

  @override
  Future<({List<Account> people, bool more})> people(
    String token,
    int id, {
    required bool followers,
    int page = 1,
  }) => _client.run(
    peopleQuery(followers: followers),
    {'id': id, 'page': page},
    (data) => parsePeople(data['Page']),
    token: token,
  );

  @override
  Future<List<Favourite>> favourites(String token) async {
    final all = <Favourite>[];
    // Four kinds with 25 each in one request. The limit is for a server that
    // never says that it is done.
    for (var page = 1; page <= 40; page++) {
      final (:found, :more) = await _client.run(
        favouritesQuery,
        {'page': page},
        parseFavourites,
        token: token,
      );
      all.addAll(found);
      if (!more) break;
    }
    return all;
  }

  @override
  Future<void> setFavourite(
    String token,
    FavouriteKind kind,
    int id, {
    required bool isFavourite,
  }) async {
    // AniList can only turn it around, so ask first how it is.
    final now = await _client.run(
      isFavouriteQuery(kind),
      {'id': id},
      (data) => asJson(data.values.single, kind.name)['isFavourite'] == true,
      token: token,
    );
    if (now == isFavourite) return;
    await _client.run(
      toggleFavouriteQuery(kind),
      {'id': id},
      (_) {},
      token: token,
    );
  }

  @override
  Future<CatalogPage> shelf(Shelf shelf, MediaType type, int page) =>
      _client.run(shelfQuery(_filter(shelf, type)), {
        'type': type.name.toUpperCase(),
        'page': page,
      }, (data) => parsePage(data['Page']));

  @override
  Future<CatalogPage> search(
    String query,
    MediaType type,
    int page, {
    SearchFilters filters = const SearchFilters(),
    Iterable<int> without = const [],
  }) => _client.run(
    searchQuery(
      searchArguments(filters, type, hasWords: query.isNotEmpty),
      hasWords: query.isNotEmpty,
      without: without.isNotEmpty,
    ),
    {
      'type': type.name.toUpperCase(),
      'page': page,
      if (query.isNotEmpty) 'search': query,
      if (without.isNotEmpty) 'without': without.toList(),
    },
    (data) => parsePage(data['Page']),
  );

  @override
  Future<List<TagInfo>> tags() => _client.run(tagsQuery, const {}, parseTags);

  @override
  Future<List<CatalogMedia>> byMalIds(MediaType type, List<int> ids) =>
      _byNumber('idMal_in', type, ids);

  @override
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids) =>
      _byNumber('id_in', type, ids);

  @override
  Future<List<Airing>> airing(
    DateTime from,
    DateTime to, {
    List<int>? only,
  }) async {
    if (only != null && only.isEmpty) return const [];
    const atOnce = 3;
    final all = <Airing>[];
    // A busy week has about four pages. The limit is for a server that never
    // says that it is done.
    for (var first = 1; first <= 12; first += atOnce) {
      final (:airings, :more) = await _client.run(
        airingQuery([
          for (var i = 0; i < atOnce; i++) first + i,
        ], only: only != null),
        {
          // Both ends are left out there.
          'from': from.millisecondsSinceEpoch ~/ 1000 - 1,
          'to': to.millisecondsSinceEpoch ~/ 1000,
          'only': ?only,
        },
        (data) => parseAirings(data, withAdult: only != null),
      );
      all.addAll(airings);
      if (!more) break;
    }
    return all..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<List<CatalogMedia>> _byNumber(
    String filter,
    MediaType type,
    List<int> ids,
  ) async {
    // AniList returns up to 50 titles in one page, and allows few requests.
    final pages = [
      for (var i = 0; i < ids.length; i += 50)
        ids.sublist(i, i + 50 > ids.length ? ids.length : i + 50),
    ];
    return [
      for (var i = 0; i < pages.length; i += 5)
        ...await _client.run(
          byNumberQuery(filter, pages.skip(i).take(5).toList()),
          {'type': type.name.toUpperCase()},
          (data) => [for (final page in data.values) ...parsePage(page).media],
        ),
    ];
  }

  @override
  Future<List<SeriesPart>> series(int id) async {
    final known = <int, SeriesNode>{};
    final asked = {id};
    var next = {id};
    // Each round goes one step further, because a title only names its
    // neighbours. Some worlds have no end, and nobody watches them in order.
    for (var round = 0; round < 6 && next.isNotEmpty; round++) {
      final found = await _client.run(seriesQuery, {
        'ids': next.take(50).toList(),
      }, parseSeries);
      for (final node in found) {
        known[node.media.ids.anilist] = node;
      }
      next = {for (final node in found) ...node.next}.difference(asked);
      asked.addAll(next);
      if (known.length > 80) break;
    }
    if (known.length < 2) return const [];
    // The longest chain of sequels is the story, wherever this one stands.
    var story = <int>{};
    final seen = <int>{};
    for (final start in known.keys) {
      if (seen.contains(start)) continue;
      final chain = <int>{};
      final open = [start];
      while (open.isNotEmpty) {
        final one = open.removeLast();
        if (known[one] case final node? when chain.add(one)) {
          open.addAll(node.main);
        }
      }
      seen.addAll(chain);
      if (chain.length > story.length) story = chain;
    }
    int order(PartialDate? date) => date?.year == null
        ? 99999999
        : date!.year! * 10000 + (date.month ?? 12) * 100 + (date.day ?? 31);
    final nodes = known.entries.toList()
      ..sort((a, b) {
        final by = order(a.value.startsOn).compareTo(order(b.value.startsOn));
        return by == 0 ? a.key.compareTo(b.key) : by;
      });
    return [
      for (final MapEntry(:key, :value) in nodes)
        SeriesPart(
          value.media,
          startsOn: value.startsOn,
          isMain: story.contains(key),
        ),
    ];
  }

  @override
  Future<CatalogDetails> details(int id) => _client.run(detailsQuery, {
    'id': id,
  }, (data) => parseDetails(data['Media']));

  @override
  Future<EpisodeStills> episodes(int id) => _client.run(episodesQuery, {
    'id': id,
  }, (data) => parseEpisodes(data['Media']));

  @override
  Future<CreditPage> characters(int id, int page) => _client.run(
    charactersQuery,
    {'id': id, 'page': page},
    (data) => parseCharacters(data['Media']),
  );

  @override
  Future<PersonDetails> person(PersonKind kind, int id) => switch (kind) {
    PersonKind.character => _client.run(characterQuery, {
      'id': id,
    }, (data) => parsePerson(kind, data['Character'])),
    PersonKind.staff => _client.run(staffQuery, {
      'id': id,
    }, (data) => parsePerson(kind, data['Staff'])),
  };

  String _filter(Shelf shelf, MediaType type) {
    final anime = type == MediaType.anime;
    final now = _now();
    return switch (shelf) {
      Shelf.trending => 'sort: [TRENDING_DESC, POPULARITY_DESC]',
      Shelf.current when anime =>
        'season: ${_season(now)}, seasonYear: ${now.year}, '
            'sort: [POPULARITY_DESC]',
      Shelf.current => 'status: RELEASING, sort: [POPULARITY_DESC]',
      Shelf.upcoming => 'status: NOT_YET_RELEASED, sort: [POPULARITY_DESC]',
      Shelf.popular => 'sort: [POPULARITY_DESC]',
      Shelf.best => 'sort: [SCORE_DESC]',
      // The best ones with few scores are names that nobody knows.
      Shelf.airing =>
        'status: RELEASING, popularity_greater: 20000, sort: [SCORE_DESC]',
      Shelf.series => 'format: TV, sort: [SCORE_DESC]',
      Shelf.movies => 'format: MOVIE, sort: [SCORE_DESC]',
      Shelf.korean => 'countryOfOrigin: "KR", sort: [POPULARITY_DESC]',
    };
  }

  /// As AniList counts them: winter is January to March.
  static String _season(DateTime date) =>
      const ['WINTER', 'SPRING', 'SUMMER', 'FALL'][(date.month - 1) ~/ 3];

  // Tracker

  @override
  Future<Account> account(String token) => _client.run(
    accountQuery,
    const {},
    (data) => parseAccount(data['Viewer']),
    token: token,
  );

  @override
  Future<List<ListItem>> list(
    String token,
    Account account,
    MediaType type,
  ) async {
    // A title can be on several custom lists as well as the one for its status.
    final items = <int, ListItem>{};
    var more = true;
    for (var chunk = 1; more; chunk++) {
      more = await _client.run(
        listQuery,
        {'user': account.id, 'type': type.name.toUpperCase(), 'chunk': chunk},
        (data) => parseListChunk(data['MediaListCollection'], items),
        token: token,
      );
    }
    final never = DateTime(0);
    return items.values.toList()..sort(
      (a, b) =>
          (b.entry.updatedAt ?? never).compareTo(a.entry.updatedAt ?? never),
    );
  }

  @override
  Future<TrackedState> state(String token, MediaType type, int mediaId) =>
      _client.run(
        stateQuery,
        {'id': mediaId},
        (data) => parseState(data['Media']),
        token: token,
      );

  @override
  Future<ListEntry> save(
    String token,
    MediaType type,
    int mediaId,
    ListChange change,
  ) => _client.run(
    saveMutation,
    {
      'mediaId': mediaId,
      // Leaving a value out keeps it. Sending null could clear it.
      'status': ?change.status?.name.toUpperCase(),
      'progress': ?change.progress,
      'progressVolumes': ?change.volumes,
      'score': ?change.score,
      'repeat': ?change.repeats,
      'startedAt': ?_fuzzy(change.startedOn),
      'completedAt': ?_fuzzy(change.finishedOn),
      'notes': ?change.notes,
      'private': ?change.isPrivate,
    },
    (data) => parseEntry(data['SaveMediaListEntry']),
    token: token,
  );

  static Map<String, int?>? _fuzzy(DateChange? change) => change == null
      ? null
      : {
          'year': change.date?.year,
          'month': change.date?.month,
          'day': change.date?.day,
        };

  @override
  Future<void> remove(String token, MediaType type, int entryId) =>
      _client.run(removeMutation, {'id': entryId}, (_) {}, token: token);
}
