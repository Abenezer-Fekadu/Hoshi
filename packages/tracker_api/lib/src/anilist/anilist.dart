import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart' show MediaType;

import '../catalogue.dart';
import '../media.dart';
import '../tracker.dart';
import 'client.dart';
import 'parsing.dart';
import 'queries.dart';

/// https://docs.anilist.co
class AniList implements Catalogue, Tracker {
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

  @override
  Uri signInUrl(String clientId) => _signInPage.replace(
    queryParameters: {'client_id': clientId, 'response_type': 'token'},
  );

  @override
  int? idOf(MediaIds ids) => ids.anilist;

  // Catalogue. Sent without a token, so it works however the sign-in is doing.

  @override
  Future<Map<Shelf, List<CatalogMedia>>> shelves(MediaType type) => _client.run(
    shelvesQuery([
      for (final shelf in Shelf.values) (shelf.name, _filter(shelf, type)),
    ]),
    {'type': type.name.toUpperCase()},
    (data) => {
      for (final shelf in Shelf.values)
        shelf: parsePage(data[shelf.name]).media,
    },
  );

  @override
  Future<CatalogPage> shelf(Shelf shelf, MediaType type, int page) =>
      _client.run(shelfQuery(_filter(shelf, type)), {
        'type': type.name.toUpperCase(),
        'page': page,
      }, (data) => parsePage(data['Page']));

  @override
  Future<CatalogPage> search(String query, MediaType type, int page) =>
      _client.run(searchQuery, {
        'type': type.name.toUpperCase(),
        'page': page,
        'search': query,
      }, (data) => parsePage(data['Page']));

  @override
  Future<CatalogDetails> details(int id) => _client.run(detailsQuery, {
    'id': id,
  }, (data) => parseDetails(data['Media']));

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
  Future<TrackedState> state(String token, int mediaId) => _client.run(
    stateQuery,
    {'id': mediaId},
    (data) => parseState(data['Media']),
    token: token,
  );

  @override
  Future<ListEntry> save(String token, int mediaId, ListChange change) =>
      _client.run(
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
  Future<void> remove(String token, int entryId) =>
      _client.run(removeMutation, {'id': entryId}, (_) {}, token: token);
}
