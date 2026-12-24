import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'views.dart';

/// A stand-in for AniList that knows the titles of this site, for trying the
/// app without an account. It answers the handful of requests Hoshi makes, by
/// the names in them; it does not understand GraphQL in general.
///
/// The list is kept in memory and starts over with the server.
class PracticeAniList {
  PracticeAniList({required List<Title> anime, required List<Title> manga})
    : _titles = {
        for (final (i, title) in anime.indexed) i + 1: ('ANIME', title),
        for (final (i, title) in manga.indexed) i + 101: ('MANGA', title),
      } {
    _put(1, {'status': 'CURRENT', 'progress': 1, 'score': 85});
    _put(3, {'status': 'COMPLETED', 'progress': unitCount, 'score': 90});
    _put(6, {'status': 'CURRENT', 'progress': 0});
    _put(8, {'status': 'PLANNING'});
    _put(12, {'status': 'PLANNING'});
    _put(101, {'status': 'CURRENT', 'progress': 2, 'score': 70});
    _put(105, {'status': 'PLANNING'});
  }

  static const token = 'practice-token';

  final Map<int, (String type, Title title)> _titles;
  final _entries = <int, Map<String, Object?>>{};
  var _clock = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5000;

  /// Where AniList would ask for permission and then show the code.
  Response signIn() => Response.ok(
    '<!doctype html><title>Practice sign-in</title>'
    '<body style="font:18px sans-serif;max-width:32em;margin:15vh auto">'
    '<h1>Copy this code into Hoshi</h1><p><code>$token</code></p>',
    headers: {'content-type': 'text/html; charset=utf-8'},
  );

  Future<Response> call(Request request) async {
    final body = jsonDecode(await request.readAsString()) as Map;
    final query = body['query'] as String;
    final variables = (body['variables'] as Map? ?? {}).cast<String, Object?>();
    final signedIn = request.headers['authorization'] == 'Bearer $token';
    if (request.headers.containsKey('authorization') && !signedIn) {
      return _json({
        'data': null,
        'errors': [
          {'message': 'Invalid token', 'status': 400},
        ],
      }, 400);
    }
    final media = _Media(this, request.requestedUri.origin);
    return _json({'data': _answer(query, variables, media)});
  }

  Object? _answer(String query, Map<String, Object?> v, _Media media) {
    if (query.contains('Viewer')) {
      return {
        'Viewer': {
          'id': 1,
          'name': 'Practice',
          'avatar': {'large': null},
        },
      };
    }
    if (query.contains('DeleteMediaListEntry')) {
      _entries.removeWhere((_, entry) => entry['id'] == v['id']);
      return {
        'DeleteMediaListEntry': {'deleted': true},
      };
    }
    if (query.contains('SaveMediaListEntry')) {
      final id = v['mediaId']! as int;
      _put(id, {...v}..remove('mediaId'));
      return {'SaveMediaListEntry': _entries[id]};
    }
    if (query.contains('MediaListCollection')) {
      return {
        'MediaListCollection': {
          'hasNextChunk': false,
          'lists': [
            {
              'entries': [
                for (final MapEntry(key: id, value: entry) in _entries.entries)
                  if (_titles[id]!.$1 == v['type'])
                    {...entry, 'media': media.card(id)},
              ],
            },
          ],
        },
      };
    }
    if (query.contains('mediaListEntry')) {
      final id = v['id']! as int;
      return {
        'Media': {...media.card(id), 'mediaListEntry': _entries[id]},
      };
    }
    if (query.contains(r'Media(id: $id)')) {
      return {'Media': media.details(v['id']! as int)};
    }

    final ids = [
      for (final MapEntry(:key, :value) in _titles.entries)
        if (value.$1 == v['type']) key,
    ];
    if (query.contains('trending:')) {
      return {
        for (final (i, name) in [
          'trending',
          'current',
          'upcoming',
          'popular',
          'best',
        ].indexed)
          name: {
            'media': [
              for (var n = 0; n < 8; n++) media.card(ids[(i * 5 + n) % 12]),
            ],
          },
      };
    }
    final words = '${v['search'] ?? ''}'.toLowerCase();
    return {
      'Page': {
        'pageInfo': {'hasNextPage': false},
        'media': [
          for (final id in ids)
            if (_titles[id]!.$2.title.toLowerCase().contains(words))
              media.card(id),
        ],
      },
    };
  }

  void _put(int id, Map<String, Object?> changes) {
    final before = _entries[id];
    _entries[id] = {
      'id': before?['id'] ?? 5000 + id,
      'status': 'CURRENT',
      'progress': 0,
      'progressVolumes': 0,
      'score': 0,
      'repeat': 0,
      'startedAt': null,
      'completedAt': null,
      'notes': null,
      'private': false,
      ...?before,
      ...changes,
      'updatedAt': _clock += 60,
    };
  }
}

class _Media {
  const _Media(this.site, this.origin);

  final PracticeAniList site;
  final String origin;

  Map<String, Object?> card(int id) {
    final (type, title) = site._titles[id]!;
    final anime = type == 'ANIME';
    final ongoing = title.status == 'ongoing';
    return {
      'id': id,
      'idMal': null,
      'type': type,
      'title': {'english': title.title, 'romaji': title.title, 'native': null},
      'coverImage': {'extraLarge': '$origin/media/covers/${title.slug}.jpg'},
      'bannerImage': null,
      'format': anime ? 'TV' : 'MANGA',
      'status': ongoing ? 'RELEASING' : 'FINISHED',
      'episodes': anime ? unitCount : null,
      'chapters': anime || ongoing ? null : unitCount,
      'volumes': anime || ongoing ? null : 2,
      'duration': anime ? 24 : null,
      'averageScore': 68 + id * 7 % 27,
      'startDate': {'year': 2026},
      'genres': title.genres,
      'nextAiringEpisode': null,
    };
  }

  Map<String, Object?> details(int id) {
    final (type, title) = site._titles[id]!;
    final first = type == 'ANIME' ? 1 : 101;
    int other(int step) => first + (id - first + step) % 12;
    return {
      ...card(id),
      'synonyms': <String>[],
      'description': title.synopsis,
      'siteUrl': 'https://anilist.co/${type.toLowerCase()}/$id',
      'externalLinks': [
        {
          'site': 'Official Site',
          'url': 'https://example.com/$id',
          'language': 'Japanese',
          'isDisabled': false,
        },
      ],
      'studios': {
        'nodes': [
          {'name': title.author},
        ],
      },
      'relations': {
        'edges': [
          {'relationType': 'SEQUEL', 'node': card(other(1))},
          {
            'relationType': 'SOURCE',
            'node': card(type == 'ANIME' ? id + 100 : id - 100),
          },
        ],
      },
      'recommendations': {
        'nodes': [
          for (var step = 3; step < 9; step++)
            {'mediaRecommendation': card(other(step))},
        ],
      },
    };
  }
}

Response _json(Object? body, [int status = 200]) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json'},
);
