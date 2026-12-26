import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import '../catalogue.dart';
import '../community.dart';
import '../exceptions.dart';
import '../media.dart';
import '../tracker.dart';

/// https://myanimelist.net/apiconfig/references/api/v2
class MyAnimeList implements Tracker, Profiles {
  /// MyAnimeList says little about a title, so [catalogue] describes the ones
  /// on a list.
  MyAnimeList(
    this._http,
    this._catalogue, {
    Uri? api,
    Uri? signInPage,
    DateTime Function()? now,
  }) : _api = api ?? Uri.parse('https://api.myanimelist.net/v2'),
       _oauth = signInPage ?? Uri.parse('https://myanimelist.net/v1/oauth2'),
       _now = now ?? DateTime.now;

  static const _timeout = Duration(seconds: 20);
  static const _pageSize = 500;

  final http.Client _http;
  final Catalogue _catalogue;
  final Uri _api;
  final Uri _oauth;
  final DateTime Function() _now;

  @override
  String get id => 'myanimelist';

  @override
  String get name => 'MyAnimeList';

  @override
  int get scoreSteps => 10;

  @override
  bool get hasPrivateEntries => false;

  /// It does not say how much it allows.
  @override
  Duration get pace => const Duration(milliseconds: 600);

  @override
  bool get listHasGaps => true;

  @override
  bool isClientId(String text) => RegExp(r'^[0-9a-f]{32}$').hasMatch(text);

  @override
  int? idOf(MediaIds ids) => ids.mal;

  // Signing in: OAuth with PKCE. MyAnimeList only knows its "plain" method, in
  // which the challenge is the secret itself.

  @override
  Uri signInUrl(String clientId, String secret) => _at(
    _oauth,
    ['authorize'],
    {
      'response_type': 'code',
      'client_id': clientId,
      'code_challenge': secret,
      'code_challenge_method': 'plain',
    },
  );

  @override
  Future<Credentials> signIn(String clientId, String answer, String secret) {
    final link = Uri.tryParse(answer);
    final code = link?.queryParameters['code'] ?? answer;
    return _credentials({
      'client_id': clientId,
      'grant_type': 'authorization_code',
      'code': code,
      'code_verifier': secret,
    });
  }

  @override
  Future<Credentials> renew(String clientId, Credentials old) => _credentials({
    'client_id': clientId,
    'grant_type': 'refresh_token',
    'refresh_token': old.refreshToken ?? (throw signInEnded(this)),
  });

  Future<Credentials> _credentials(Map<String, String> form) => _send(
    'POST',
    _at(_oauth, ['token']),
    (json) => Credentials(
      json.string('access_token'),
      refreshToken: json.stringOrNull('refresh_token'),
      // A little early, so that it does not end on the way.
      expiresAt: switch (json.numberOrNull('expires_in')) {
        null => null,
        final seconds => _now().add(Duration(seconds: seconds.round() - 60)),
      },
    ),
    form: form,
    // Whatever it dislikes about a code or token, only a new sign-in helps.
    refusal: signInEnded(this),
  );

  // The list

  @override
  Future<Account> account(String token) =>
      _send('GET', _at(_api, ['users', '@me']), _account, token: token);

  static Account _account(Json json) => Account(
    id: _int(json, 'id'),
    name: json.string('name'),
    avatar: switch (json.httpUriOrNull('picture')) {
      null => null,
      final url => RemoteFile(url),
    },
  );

  /// It tells only about the person who is signed in, and counts no manga.
  @override
  Future<Profile> profile(String token, {int? id}) => _send(
    'GET',
    _at(_api, ['users', '@me'], {'fields': 'anime_statistics,joined_at'}),
    (json) {
      final counted = switch (json['anime_statistics']) {
        null => null,
        final value => asJson(value, 'statistics'),
      };
      final mean = counted?.numberOrNull('mean_score') ?? 0;
      final name = json.string('name');
      return Profile(
        account: _account(json),
        link: Uri.https('myanimelist.net', '/profile/$name'),
        since: DateTime.tryParse(json.stringOrNull('joined_at') ?? ''),
        anime: counted == null
            ? null
            : ProfileFigures(
                titles: counted.numberOrNull('num_items')?.round() ?? 0,
                units: counted.numberOrNull('num_episodes')?.round() ?? 0,
                minutes: switch (counted.numberOrNull('num_days_watched')) {
                  null => null,
                  final days => (days * 24 * 60).round(),
                },
                meanScore: mean == 0 ? null : mean * 10,
              ),
      );
    },
    token: token,
  );

  @override
  Future<List<ListItem>> list(
    String token,
    Account account,
    MediaType type,
  ) async {
    final entries = <int, ListEntry>{};
    var more = true;
    for (var offset = 0; more; offset += _pageSize) {
      more = await _send(
        'GET',
        _at(
          _api,
          ['users', '@me', '${type.name}list'],
          {
            'fields': 'list_status{${_fields(type)}}',
            'sort': 'list_updated_at',
            'limit': '$_pageSize',
            'offset': '$offset',
            'nsfw': 'true',
          },
        ),
        (json) {
          for (final row in json.list('data')) {
            final item = asJson(row, 'data');
            final id = _int(asJson(item['node'], 'node'), 'id');
            entries[id] = _entry(type, id, item['list_status']);
          }
          final paging = json['paging'];
          return paging is Map && paging['next'] != null;
        },
        token: token,
      );
    }
    final media = {
      for (final media in await _catalogue.byMalIds(type, [...entries.keys]))
        ?media.ids.mal: media,
    };
    final never = DateTime(0);
    return [
      for (final MapEntry(key: id, value: entry) in entries.entries)
        if (media[id] case final media?) ListItem(media, entry),
    ]..sort(
      (a, b) =>
          (b.entry.updatedAt ?? never).compareTo(a.entry.updatedAt ?? never),
    );
  }

  @override
  Future<TrackedState> state(String token, MediaType type, int mediaId) =>
      _send(
        'GET',
        _at(
          _api,
          [type.name, '$mediaId'],
          {'fields': '${_count(type)},my_list_status{${_fields(type)}}'},
        ),
        (json) {
          final entry = json['my_list_status'];
          final count = _int(json, _count(type));
          return (
            entry: entry == null ? null : _entry(type, mediaId, entry),
            // It writes 0 for what is not known yet.
            unitCount: count == 0 ? null : count,
          );
        },
        token: token,
      );

  @override
  Future<ListEntry> save(
    String token,
    MediaType type,
    int mediaId,
    ListChange change,
  ) async {
    final anime = type == MediaType.anime;
    final saved = await _send(
      'PATCH',
      _at(_api, [type.name, '$mediaId', 'my_list_status']),
      (json) => _entry(type, mediaId, json),
      token: token,
      form: {
        if (change.status case final status?) ...{
          'status': _statusName(type, status),
          anime ? 'is_rewatching' : 'is_rereading':
              '${status == ListStatus.repeating}',
        },
        (anime ? 'num_watched_episodes' : 'num_chapters_read'): ?change.progress
            ?.toString(),
        if (!anime) 'num_volumes_read': ?change.volumes?.toString(),
        'score': ?_score(change.score)?.toString(),
        (anime ? 'num_times_rewatched' : 'num_times_reread'): ?change.repeats
            ?.toString(),
        // Nothing at all clears a date.
        if (change.startedOn case (:final date)) 'start_date': _dateText(date),
        if (change.finishedOn case (:final date))
          'finish_date': _dateText(date),
        'comments': ?change.notes,
      },
    );
    try {
      // The answer leaves out some of what is stored, such as dates.
      return (await state(token, type, mediaId)).entry ?? saved;
    } on TrackerException {
      return saved;
    }
  }

  @override
  Future<void> remove(String token, MediaType type, int entryId) async {
    try {
      await _send(
        'DELETE',
        _at(_api, [type.name, '$entryId', 'my_list_status']),
        (_) {},
        token: token,
      );
    } on _NotFound {
      // It was not on the list any more.
    }
  }

  // Requests

  static Uri _at(Uri base, List<String> path, [Map<String, String>? query]) =>
      base.replace(
        pathSegments: [...base.pathSegments, ...path],
        queryParameters: query,
      );

  Future<T> _send<T>(
    String method,
    Uri address,
    T Function(Json json) parse, {
    String? token,
    Map<String, String>? form,
    TrackerException? refusal,
  }) async {
    final http.Response response;
    try {
      final request = http.Request(method, address);
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (form != null) request.bodyFields = form;
      response = await http.Response.fromStream(
        await _http.send(request),
      ).timeout(_timeout);
    } on Exception catch (error) {
      throw TrackerException(
        'MyAnimeList could not be reached. Check your connection.',
        temporary: true,
        cause: error,
      );
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    final status = response.statusCode;
    if (status >= 400) throw _failure(status, text, refusal);
    try {
      final body = text.trim().isEmpty ? null : jsonDecode(text);
      // Removing something is answered with an empty list or nothing.
      return parse(body is Map ? asJson(body, 'response') : const {});
    } on FormatException catch (error) {
      throw TrackerException(
        'MyAnimeList sent something Hoshi does not understand.',
        cause: 'HTTP $status: ${error.message}',
      );
    }
  }

  TrackerException _failure(int status, String text, TrackerException? no) {
    final cause = 'HTTP $status: ${text.length > 200 ? '…' : text}';
    if (text.contains('invalid_client')) {
      return TrackerException(
        'MyAnimeList does not know the client ID of this copy of Hoshi.',
        cause: cause,
      );
    }
    if (status == 401) return signInEnded(this);
    if (no != null && status == 400) return no;
    // A 403 comes from what guards the site, not from the list itself.
    if (status == 403 || status == 429 || status >= 500) {
      return TrackerException(
        'MyAnimeList is not working right now. Try again later.',
        cause: cause,
        temporary: true,
      );
    }
    if (status == 404) return _NotFound(cause);
    return TrackerException(
      text.contains('invalid_content')
          ? 'MyAnimeList has not approved this title yet, so it cannot be on '
                'a list.'
          : 'MyAnimeList did not accept this.',
      cause: cause,
    );
  }
}

class _NotFound extends TrackerException {
  const _NotFound(Object cause)
    : super('MyAnimeList does not have this title.', cause: cause);
}

String _count(MediaType type) =>
    type == MediaType.anime ? 'num_episodes' : 'num_chapters';

/// These have to be asked for by name. The rest always comes along.
String _fields(MediaType type) =>
    'start_date,finish_date,comments,'
    '${type == MediaType.anime ? 'num_times_rewatched' : 'num_times_reread'}';

ListEntry _entry(MediaType type, int id, Object? value) {
  final json = asJson(value, 'list_status');
  final anime = type == MediaType.anime;
  final again = json[anime ? 'is_rewatching' : 'is_rereading'] == true;
  return ListEntry(
    id: id,
    status: again
        ? ListStatus.repeating
        : switch (json['status']) {
            'completed' => ListStatus.completed,
            'on_hold' => ListStatus.paused,
            'dropped' => ListStatus.dropped,
            'plan_to_watch' || 'plan_to_read' => ListStatus.planning,
            _ => ListStatus.current,
          },
    progress: _int(json, anime ? 'num_episodes_watched' : 'num_chapters_read'),
    volumes: _int(json, 'num_volumes_read'),
    score: _int(json, 'score') * 10,
    repeats: _int(json, anime ? 'num_times_rewatched' : 'num_times_reread'),
    startedOn: _date(json['start_date']),
    finishedOn: _date(json['finish_date']),
    notes: json.stringOrNull('comments') ?? '',
    updatedAt: DateTime.tryParse('${json['updated_at']}'),
  );
}

String _statusName(MediaType type, ListStatus status) {
  final anime = type == MediaType.anime;
  return switch (status) {
    ListStatus.current ||
    ListStatus.repeating => anime ? 'watching' : 'reading',
    ListStatus.planning => anime ? 'plan_to_watch' : 'plan_to_read',
    ListStatus.completed => 'completed',
    ListStatus.paused => 'on_hold',
    ListStatus.dropped => 'dropped',
  };
}

/// From 100 steps to 10. A low score must not turn into none.
int? _score(int? score) =>
    score == null || score == 0 ? score : (score / 10).round().clamp(1, 10);

int _int(Json json, String key) => json.numberOrNull(key)?.round() ?? 0;

/// May be only "2023" or "2023-09", for which there is no exact day.
DateTime? _date(Object? value) =>
    '$value'.length == 10 ? DateTime.tryParse('$value') : null;

String _dateText(DateTime? date) => date == null
    ? ''
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
