import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'views.dart';

/// A stand-in for MyAnimeList, for the requests Hoshi makes. Its numbers are
/// those of `malIdOf`, and its list differs from the one at the stand-in for
/// AniList. Kept in memory, so it starts over with the server.
///
/// Sign-ins last an hour, and are then renewed like the real ones.
class PracticeMyAnimeList {
  static const _lifetime = Duration(hours: 1);

  PracticeMyAnimeList() {
    _change('anime', 1, {'status': 'watching', 'num_watched_episodes': '1'});
    _change('anime', 2, {'status': 'watching', 'num_watched_episodes': '2'});
    _change('anime', 5, {'status': 'completed', 'num_watched_episodes': '3'});
    _change('manga', 1, {'status': 'reading', 'num_chapters_read': '2'});
    _change('manga', 7, {'status': 'on_hold', 'num_chapters_read': '1'});
  }

  final _entries = <(String type, int id), Map<String, Object?>>{};
  final _challenges = <String, String>{};
  var _issued = 0;
  DateTime? _endsAt;
  var _clock = DateTime.now().toUtc().subtract(const Duration(days: 1));

  Future<Response> call(Request request) async {
    final query = request.url.queryParameters;
    final form = request.method == 'GET'
        ? const <String, String>{}
        : Uri.splitQueryString(await request.readAsString());
    switch (request.url.pathSegments) {
      case ['oauth2', 'authorize']:
        return _ask(query);
      case ['oauth2', 'token']:
        return _token(form);
    }
    // The two services that know about episodes go by the same numbers, and
    // are open to everybody.
    switch (request.url.pathSegments) {
      case ['aniskip', 'skip-times', _, final episode]:
        return episode == '3'
            ? _json({'found': false, 'results': const <Object>[]}, 404)
            : _json({
                'found': true,
                'results': [
                  for (final (type, start, end) in const [
                    ('op', 4.0, 12.0),
                    ('ed', 40.0, 50.0),
                  ])
                    {
                      'interval': {'startTime': start, 'endTime': end},
                      'skipType': type,
                      'episodeLength': 0,
                    },
                ],
              });
      case ['anizip']:
        return _json({
          'episodes': {
            for (var i = 1; i <= unitCount; i++)
              '$i': {
                'episode': '$i',
                'title': {'en': i == 1 ? 'The first ferry' : null},
                'overview':
                    'The islands have moved again, and the lamp on the pier '
                    'points the wrong way. Someone has to row out before the '
                    'last ferry leaves, and only Umi knows the way back '
                    'without a light.',
                'runtime': i == 2 ? 48 : null,
              },
            'S1': {'title': null},
          },
        });
      // Pages for people, which Hoshi reads as well.
      case ['anime', final id]:
        String song(String name, String artist, String about) =>
            '<tr><td></td><td><span class="theme-song-title">"$name"</span>'
            '<span class="theme-song-artist"> by $artist</span> '
            '<span class="theme-song-episode">$about</span></td></tr>';
        return _page('''
<div class="theme-songs js-theme-songs opnening"><table>
${song('Tide Table (潮時)', 'Aoi Sato', '(eps 1-3)')}
${song('Lamp', 'The Ferrymen', '(eps 4)')}
</table></div>
<div class="theme-songs js-theme-songs ending"><table>
${song('Row Home', 'Hana Mori', '')}
</table></div>${_news('anime', id)}''');
      // This one has neither songs nor news.
      case ['manga', '7']:
        return _page('');
      case ['manga', final id]:
        return _page(_news('manga', id));
      case [final String type, final String id, '_', 'news']:
        return _page(_news(type, id));
      case ['anime', _, '_', 'episode']:
        return _page(
          [
            '<table>',
            for (var i = 1; i <= unitCount; i++)
              '<tr class="episode-list-data">'
                  '<td class="episode-number" data-raw="$i">$i</td><td>'
                  '${switch (i) {
                    2 => '<span class="icon-episode-type-bg">Filler</span>',
                    4 => '<span class="icon-episode-type-bg">Recap</span>',
                    _ => '',
                  }}Episode $i</td></tr>',
            '</table>',
          ].join(),
        );
    }
    if (request.headers['authorization'] != 'Bearer mal-token-$_issued' ||
        DateTime.now().isAfter(_endsAt!)) {
      return _json({'error': 'invalid_token'}, 401);
    }
    switch (request.url.pathSegments) {
      case ['v2', 'users', '@me']:
        return _json({
          'id': 7,
          'name': 'Practice MAL',
          if (query.containsKey('fields')) ...{
            'joined_at': '2019-04-01T10:00:00+00:00',
            'anime_statistics': {
              'num_items': 31,
              'num_episodes': 402,
              'num_days_watched': 6.8,
              'mean_score': 7.4,
            },
          },
        });

      case ['v2', 'users', '@me', 'animelist']:
        return _list('anime', query);
      case ['v2', 'users', '@me', 'mangalist']:
        return _list('manga', query);

      case ['v2', final type && ('anime' || 'manga'), final number, ...]:
        final id = int.tryParse(number) ?? 0;
        if (id < 1 || id > 11) return _json({'error': 'not_found'}, 404);
        if (request.url.pathSegments.last != 'my_list_status') {
          return _json({
            'id': id,
            type == 'anime' ? 'num_episodes' : 'num_chapters': unitCount,
            'my_list_status': ?_entries[(type, id)],
          });
        }
        if (request.method == 'DELETE') {
          return _entries.remove((type, id)) == null
              ? _json({'error': 'not_found'}, 404)
              : _json(const <Object>[]);
        }
        _change(type, id, form);
        return _json(
          {..._entries[(type, id)]!}
            ..remove('start_date')
            ..remove('finish_date'),
        );
    }
    return _json({'error': 'not_found'}, 404);
  }

  Response _ask(Map<String, String> query) {
    final secret = query['code_challenge'] ?? '';
    if (secret.length < 43 || query['response_type'] != 'code') {
      return _json({'error': 'invalid_request'}, 400);
    }
    final code = 'mal-code-${_challenges.length + 1}';
    _challenges[code] = secret;
    final link = 'hoshi://myanimelist?code=$code';
    return Response.ok(
      '<!doctype html><title>Practice sign-in</title>'
      '<body style="font:18px sans-serif;max-width:32em;margin:15vh auto">'
      '<h1>Allow Hoshi to use your MyAnimeList?</h1>'
      '<p><a href="$link">Allow</a></p>'
      '<p>Or copy this address into Hoshi: <code>$link</code></p>',
      headers: {'content-type': 'text/html; charset=utf-8'},
    );
  }

  Response _token(Map<String, String> form) {
    final allowed = switch (form['grant_type']) {
      // Every code works once.
      'authorization_code' =>
        form['code_verifier'] != null &&
            _challenges.remove(form['code']) == form['code_verifier'],
      'refresh_token' => form['refresh_token'] == 'mal-refresh-$_issued',
      _ => false,
    };
    if (!allowed) return _json({'error': 'invalid_grant'}, 400);
    _issued++;
    _endsAt = DateTime.now().add(_lifetime);
    return _json({
      'token_type': 'Bearer',
      'expires_in': _lifetime.inSeconds,
      'access_token': 'mal-token-$_issued',
      'refresh_token': 'mal-refresh-$_issued',
    });
  }

  Response _list(String type, Map<String, String> query) {
    final limit = int.parse(query['limit'] ?? '100');
    final offset = int.parse(query['offset'] ?? '0');
    final all = [
      for (final MapEntry(key: (kind, id), :value) in _entries.entries)
        if (kind == type)
          {
            'node': {'id': id, 'title': '$type $id'},
            'list_status': value,
          },
    ];
    return _json({
      'data': all.skip(offset).take(limit).toList(),
      'paging': {
        if (all.length > offset + limit)
          'next': 'https://api.myanimelist.net/v2/users/@me/${type}list',
      },
    });
  }

  void _change(String type, int id, Map<String, String> form) {
    final anime = type == 'anime';
    final entry = _entries[(type, id)] ??= {
      'status': anime ? 'watching' : 'reading',
      'score': 0,
      if (anime) ...{
        'num_episodes_watched': 0,
        'is_rewatching': false,
        'num_times_rewatched': 0,
      } else ...{
        'num_chapters_read': 0,
        'num_volumes_read': 0,
        'is_rereading': false,
        'num_times_reread': 0,
      },
      'comments': '',
    };
    for (final MapEntry(:key, :value) in form.entries) {
      final name = key == 'num_watched_episodes' ? 'num_episodes_watched' : key;
      if (name.endsWith('_date')) {
        value.isEmpty ? entry.remove(name) : entry[name] = value;
      } else {
        entry[name] = switch (name) {
          'status' || 'comments' => value,
          'is_rewatching' || 'is_rereading' => value == 'true',
          _ => int.parse(value),
        };
      }
    }
    _clock = _clock.add(const Duration(minutes: 1));
    entry['updated_at'] = _clock.toIso8601String();
  }
}

Response _json(Object? body, [int status = 200]) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json'},
);

Response _page(String content) => Response.ok(
  '<!doctype html><div id="contentWrapper">$content</div>',
  headers: {'content-type': 'text/html; charset=utf-8'},
);

String _news(String type, String id) => [
  for (final (index, title) in const [
    'A second season sails next spring',
    'The cast talks about a year at sea',
  ].indexed)
    '<div class="clearfix"><p class="spaceit">'
        '<a href="/news/$type-$id-$index"><strong>$title</strong></a>'
        '</p><div class="clearfix"><p>The studio said so on its site, '
        'and more.<a href="/news/$type-$id-$index">read more</a></p>'
        '</div><p class="lightLink spaceit">'
        '${index == 0 ? 'Yesterday, 3:00 PM' : 'Mar 10, 2026 1:00 PM'}'
        ' by <a href="/profile/x">x</a></p></div>',
].join();
