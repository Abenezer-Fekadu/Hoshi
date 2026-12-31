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

  /// An anime that is still running, with its number of episodes known.
  static const longId = 1;

  static const token = 'practice-token';

  final Map<int, (String type, Title title)> _titles;
  final _entries = <int, Map<String, Object?>>{};
  var _clock = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5000;

  /// Where AniList would ask for permission and then show the code.
  Response signIn() => Response.ok(
    '<!doctype html><title>Practice sign-in</title>'
    '<body style="font:18px sans-serif;max-width:32em;margin:15vh auto">'
    '<h1>Let Hoshi use your list?</h1>'
    '<p><a href="hoshi://anilist#access_token=$token&token_type=Bearer">Yes'
    '</a></p><p>Or copy this code into Hoshi: <code>$token</code></p>',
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

  /// Other members, by their number. The person using the app is the first.
  static const _members = ['Practice', 'Mika', 'Ren', 'Sora'];
  final _followed = <int>{2, 3};
  final _liked = <int>{};

  Map<String, Object?> _member(int id) => {
    'id': id,
    'name': _members[id - 1],
    'avatar': {'large': null},
  };

  Map<String, Object?> _profile(int id, _Media media) => {
    ..._member(id),
    'about': '<p>I like <b>stars</b>.<br>And long series.</p>',
    'bannerImage': null,
    'siteUrl': 'https://anilist.co/user/${_members[id - 1]}',
    'createdAt': 1600000000,
    'isFollowing': _followed.contains(id),
    'isFollower': id == 2 || id == 4,
    'statistics': {
      'anime': {
        'count': 40 * id,
        'episodesWatched': 612 * id,
        'minutesWatched': 14688 * id,
        'meanScore': 74.5,
        'genres': [
          {'genre': 'Adventure', 'count': 21},
          {'genre': 'Slice of Life', 'count': 12},
        ],
      },
      'manga': {'count': 9 * id, 'chaptersRead': 830 * id, 'meanScore': 0},
    },
    'favourites': {
      'anime': {
        'nodes': [for (final id in _favourites['anime']!) media.card(id)],
      },
      'manga': {
        'nodes': [for (final id in _favourites['manga']!) media.card(id)],
      },
    },
  };

  List<Map<String, Object?>> _activities(_Media media) {
    Map<String, Object?> activity(
      int id,
      int by,
      int hours,
      Map<String, Object?> what,
    ) => {
      'id': id,
      'createdAt':
          DateTime.now()
              .subtract(Duration(hours: hours))
              .millisecondsSinceEpoch ~/
          1000,
      'siteUrl': 'https://anilist.co/activity/$id',
      'likeCount': 2 + (_liked.contains(id) ? 1 : 0),
      'isLiked': _liked.contains(id),
      'replyCount': 0,
      'user': _member(by),
      ...what,
    };
    Map<String, Object?> on(int title, String status, [String? progress]) => {
      'status': status,
      'progress': progress,
      'media': {...media.card(title), 'isAdult': false},
    };
    return [
      activity(509, 2, 1, on(1, 'watched episode', '3 - 4')),
      activity(508, 3, 4, {'text': '<p>What a week for robots!</p>'}),
      activity(507, 2, 9, on(101, 'read chapter', '5')),
      activity(506, 1, 12, on(3, 'completed')),
      activity(505, 4, 20, on(6, 'plans to watch')),
      activity(504, 3, 90, on(8, 'watched episode', '1')),
    ];
  }

  /// By the names that AniList has for them.
  final _favourites = <String, List<int>>{
    'anime': [3, 1],
    'manga': [101],
    'characters': [1],
    'staff': [263],
  };

  Object? _answer(String query, Map<String, Object?> v, _Media media) {
    if (query.contains('ToggleFavourite(')) {
      final kind = RegExp(r'ToggleFavourite\((\w+)Id').firstMatch(query)![1]!;
      final ids = _favourites[kind == 'character' ? 'characters' : kind]!;
      final id = v['id']! as int;
      if (!ids.remove(id)) ids.insert(0, id);
      return {
        'ToggleFavourite': {
          'anime': {
            'pageInfo': {'total': _favourites['anime']!.length},
          },
        },
      };
    }
    if (query.contains('{ isFavourite }')) {
      final id = v['id']! as int;
      final type = RegExp(r'\{ (\w+)\(id').firstMatch(query)![1]!;
      final ids = switch (type) {
        'Character' => _favourites['characters']!,
        'Staff' => _favourites['staff']!,
        _ => [..._favourites['anime']!, ..._favourites['manga']!],
      };
      return {
        type: {'isFavourite': ids.contains(id)},
      };
    }
    if (query.contains('characters(page: \$page, perPage: 25) {')) {
      Map<String, Object?> page(
        String kind,
        Map<String, Object?> Function(int id) of,
      ) => {
        'pageInfo': {'hasNextPage': false},
        'nodes': [for (final id in _favourites[kind]!) of(id)],
      };
      return {
        'Viewer': {
          'id': 1,
          'favourites': {
            'anime': page('anime', media.card),
            'manga': page('manga', media.card),
            'characters': page('characters', media.character),
            'staff': page('staff', media.staff),
          },
        },
      };
    }
    if (query.contains('statistics {')) {
      final id = v['id'] as int? ?? 1;
      return {
        query.contains('Viewer') ? 'Viewer' : 'User': _profile(id, media),
      };
    }
    if (query.contains('activities(')) {
      final of = v['user'] as int?;
      return {
        'Page': {
          'activities': [
            for (final activity in _activities(media))
              if ((activity['createdAt']! as int) > (v['since']! as int) &&
                  (of == null
                      ? _followed.contains((activity['user']! as Map)['id'])
                      : (activity['user']! as Map)['id'] == of))
                activity,
          ],
        },
      };
    }
    if (query.contains('ToggleLikeV2')) {
      final id = v['id']! as int;
      if (!_liked.remove(id)) _liked.add(id);
      return {
        'ToggleLikeV2': {
          'isLiked': _liked.contains(id),
          'likeCount': 2 + (_liked.contains(id) ? 1 : 0),
        },
      };
    }
    if (query.contains('ToggleFollow')) {
      final id = v['id']! as int;
      if (!_followed.remove(id)) _followed.add(id);
      return {
        'ToggleFollow': {'id': id, 'isFollowing': _followed.contains(id)},
      };
    }
    if (query.contains('followers(') || query.contains('following(')) {
      final followers = query.contains('followers(');
      return {
        'Page': {
          'pageInfo': {'hasNextPage': false},
          followers ? 'followers' : 'following': [
            for (final id in followers ? const [2, 4] : _followed) _member(id),
          ],
        },
      };
    }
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
            // A list of one's own has titles that are on another one too.
            {
              'name': 'Rainy days',
              'isCustomList': true,
              'entries': [
                for (final MapEntry(key: id, value: entry)
                    in _entries.entries.take(3))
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
    if (query.contains('characters(page:')) {
      return {
        'Media': {'characters': media.characters(v['page']! as int)},
      };
    }
    if (query.contains('Character(id:')) {
      return {'Character': media.character(v['id']! as int)};
    }
    if (query.contains('Staff(id:')) {
      return {'Staff': media.staff(v['id']! as int)};
    }
    if (query.contains('streamingEpisodes')) {
      return {'Media': media.episodes()};
    }
    if (query.contains(r'Media(id: $id)')) {
      return {'Media': media.details(v['id']! as int)};
    }

    if (query.contains('notifications(')) {
      int ago(int hours) =>
          DateTime.now()
              .subtract(Duration(hours: hours))
              .millisecondsSinceEpoch ~/
          1000;
      return {
        'Page': {
          'notifications': [
            {
              '__typename': 'RelatedMediaAdditionNotification',
              'id': 903,
              'context': ' was recently added to the site.',
              'createdAt': ago(3),
              'media': {
                ...media.card(8),
                'siteUrl': 'https://anilist.co/anime/8',
              },
            },
            {
              '__typename': 'ActivityLikeNotification',
              'id': 902,
              'context': ' liked your activity.',
              'createdAt': ago(20),
              'activityId': 77,
              'user': {
                'name': 'Mika',
                'siteUrl': 'https://anilist.co/user/Mika',
                'avatar': {'large': null},
              },
            },
          ],
        },
      };
    }
    if (query.contains('airingSchedules')) {
      final only = v['only'] as List?;
      final found = [
        for (final MapEntry(key: id, value: (type, _)) in _titles.entries)
          if (type == 'ANIME' && (only == null || only.contains(id)))
            if (media.card(id) case {
              'nextAiringEpisode': {
                'episode': final int episode,
                'airingAt': final int first,
              },
              'episodes': final int count,
            })
              // Every week another one, for as long as the title goes on.
              for (var step = -1; step < 2; step++)
                if (first + step * 7 * 86400 case final at
                    when at > (v['from']! as int) &&
                        at < (v['to']! as int) &&
                        (step < 1 || episode < count))
                  {
                    'episode': episode + step,
                    'airingAt': at,
                    'media': {...media.card(id), 'isAdult': false},
                  },
      ];
      return {
        for (final page in RegExp(r'(p\d+): Page').allMatches(query))
          page[1]!: {
            'pageInfo': {'hasNextPage': false},
            'airingSchedules': page[1] == 'p1' ? found : const <Object>[],
          },
      };
    }

    if (query.contains(r'id_in: $ids')) {
      return {
        'Page': {
          'media': [
            for (final id in v['ids']! as List) media.inStory(id as int),
          ],
        },
      };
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
    if (query.contains('id_in:')) {
      return {
        for (final page in RegExp(
          r'(p\d+): Page.*?id_in: \[([^\]]*)\]',
        ).allMatches(query))
          page[1]!: {
            'media': [
              for (final id in ids)
                if (page[2]!.split(', ').contains('$id')) media.card(id),
            ],
          },
      };
    }
    if (query.contains('idMal_in:')) {
      return {
        for (final page in RegExp(
          r'(p\d+): Page.*?idMal_in: \[([^\]]*)\]',
        ).allMatches(query))
          page[1]!: {
            'media': [
              for (final id in ids)
                if (page[2]!.split(', ').contains('${malIdOf(id)}'))
                  media.card(id),
            ],
          },
      };
    }
    if (query.contains('MediaTagCollection')) {
      return {
        'MediaTagCollection': [
          for (final name in [..._tags, 'Pirates', 'Isekai'])
            {
              'name': name,
              'category': 'Theme-Other',
              'description': 'Has much to do with ${name.toLowerCase()}.',
              'isAdult': false,
            },
        ],
      };
    }
    final without = v['without'] as List? ?? const [];
    final found = _search('${v['search'] ?? ''}', query, [
      for (final id in ids)
        if (!without.contains(id)) media.card(id),
    ]);
    return {
      'Page': {
        'pageInfo': {'hasNextPage': false},
        'media': found,
      },
    };
  }

  /// Understands the filters that Hoshi writes into the request.
  List<Map<String, Object?>> _search(
    String words,
    String query,
    List<Map<String, Object?>> cards,
  ) {
    final filters = {
      for (final match in RegExp(
        r'(\w+): (\[[^\]]*\]|"[^"]*"|\w+)',
      ).allMatches(query.split('media(').last.split(') {').first))
        match[1]!: match[2]!,
    };
    List<String>? several(String name) => filters[name] == null
        ? null
        : [
            for (final word
                in filters[name]!.replaceAll(RegExp(r'[\[\]"]'), '').split(','))
              if (word.trim().isNotEmpty) word.trim(),
          ];
    int? number(String name) => int.tryParse(filters[name] ?? '');
    bool within(Object? value, String name) {
      final (more, less) = (
        number('${name}_greater'),
        number('${name}_lesser'),
      );
      if (more == null && less == null) return true;
      return value is int &&
          (more == null || value > more) &&
          (less == null || value < less);
    }

    String title(Map<String, Object?> card) =>
        (card['title']! as Map)['romaji']! as String;
    final found = [
      for (final card in cards)
        if (title(card).toLowerCase().contains(words.toLowerCase()) &&
            (several('genre_in') ?? const []).every(
              (card['genres']! as List).contains,
            ) &&
            !(several('genre_not_in') ?? const []).any(
              (card['genres']! as List).contains,
            ) &&
            (several('format_in')?.contains(card['format']) ?? true) &&
            (several('status_in')?.contains(card['status']) ?? true) &&
            within(card['averageScore'], 'averageScore') &&
            within(card['episodes'], 'episodes') &&
            within(card['chapters'], 'chapters') &&
            within(
              ((card['startDate']! as Map)['year']! as int) * 10000 + 1003,
              'startDate',
            ))
          card,
    ];
    switch (filters['sort']) {
      case '[SCORE_DESC]':
        found.sort(
          (a, b) => (b['averageScore']! as int) - (a['averageScore']! as int),
        );
      case '[TITLE_ROMAJI]':
        found.sort((a, b) => title(a).compareTo(title(b)));
    }
    return found;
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

/// The number at the stand-in for MyAnimeList, which counts anime and manga
/// separately. The last title of each kind is missing there.
int? malIdOf(int id) => id % 100 == 12 ? null : id % 100;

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
      'idMal': malIdOf(id),
      'type': type,
      'title': {'english': title.title, 'romaji': title.title, 'native': null},
      'coverImage': {'extraLarge': '$origin/media/covers/${title.slug}.jpg'},
      'bannerImage': null,
      'format': anime ? 'TV' : 'MANGA',
      'countryOfOrigin': 'JP',
      'status': ongoing ? 'RELEASING' : 'FINISHED',
      // One of them is announced to be longer than what is out so far.
      'episodes': anime
          ? (id == PracticeAniList.longId ? unitCount + 2 : unitCount)
          : null,
      'chapters': anime || ongoing ? null : unitCount,
      'volumes': anime || ongoing ? null : 2,
      'duration': anime ? 24 : null,
      'averageScore': 68 + id * 7 % 27,
      'startDate': {'year': 2026, 'month': 1 + id % 12, 'day': 4},
      'genres': title.genres,
      'nextAiringEpisode': anime && ongoing
          ? {
              'episode': unitCount + 1,
              'airingAt':
                  DateTime.now()
                      .add(Duration(days: 1 + id % 6, hours: id))
                      .millisecondsSinceEpoch ~/
                  1000,
            }
          : null,
    };
  }

  /// Three titles at a time belong together: two seasons and a side story.
  List<Map<String, Object?>> _story(int id) {
    Map<String, Object?> to(String relation, int step) => {
      'relationType': relation,
      'node': card(id + step),
    };
    return switch ((id - 1) % 100 % 3) {
      0 => [to('SEQUEL', 1), to('SIDE_STORY', 2)],
      1 => [to('PREQUEL', -1)],
      _ => [to('PARENT', -2)],
    };
  }

  Map<String, Object?> inStory(int id) => {
    ...card(id),
    'relations': {'edges': _story(id)},
  };

  /// The last one has no picture yet, as happens.
  Map<String, Object?> episodes() => {
    'episodes': unitCount,
    'duration': 24,
    'streamingEpisodes': [
      for (var i = unitCount - 1; i >= 1; i--)
        {
          'title': 'Episode $i - Low tide, part $i',
          'thumbnail': '$origin/media/stills/$i.jpg',
        },
    ],
  };

  Map<String, Object?> _named(int id, String name) => {
    'id': id,
    'name': {'full': name},
    'image': {'large': null},
  };

  /// Two pages, with the same people in every title.
  Map<String, Object?> characters(int page) => {
    'pageInfo': {'hasNextPage': page == 1},
    'edges': [
      for (final (i, name) in _cast.indexed)
        if (i < 4 == (page == 1))
          {
            'role': i < 2 ? 'MAIN' : 'SUPPORTING',
            'node': _named(i + 1, name),
            'voiceActors': [_named(263, 'Aoi Sato')],
          },
    ],
  };

  Map<String, Object?> _person(int id, String name) => {
    ..._named(id, name),
    'name': {
      'full': name,
      'native': 'れんしゅう',
      'alternative': ['The practice one'],
    },
    'description':
        '__Height:__ 158 cm\n\nA friend of [Yuki](https://anilist.co/character/4)'
        ' who _never_ gives up.~!Until the end.!~',
    'gender': 'Female',
    'age': '17',
    'bloodType': 'A',
    'dateOfBirth': {'year': null, 'month': 8, 'day': 6},
    'favourites': 2310,
    'siteUrl': 'https://anilist.co/character/$id',
  };

  Map<String, Object?> character(int id) => {
    ..._person(id, _cast[(id - 1) % _cast.length]),
    'media': {
      'edges': [
        for (final title in [1, 2, 101])
          {
            'characterRole': title == 1 ? 'MAIN' : 'SUPPORTING',
            'node': card(title),
            'voiceActors': [
              {..._named(263, 'Aoi Sato'), 'languageV2': 'Japanese'},
              {..._named(264, 'Clara Beck'), 'languageV2': 'German'},
            ],
          },
      ],
    },
  };

  Map<String, Object?> staff(int id) => {
    ..._person(id, id == 263 ? 'Aoi Sato' : 'Sora Aizawa'),
    'homeTown': 'Sendai, Japan',
    'yearsActive': [2004],
    'primaryOccupations': ['Voice actor'],
    'dateOfDeath': null,
    'characterMedia': {
      'edges': [
        {
          'node': card(1),
          'characters': [_named(1, _cast[0]), _named(4, _cast[3]), null],
        },
      ],
    },
    'staffMedia': {
      'edges': [
        {'staffRole': 'Director', 'node': card(3)},
        {'staffRole': 'Storyboard', 'node': card(3)},
      ],
    },
  };

  Map<String, Object?> details(int id) {
    final (type, title) = site._titles[id]!;
    final first = type == 'ANIME' ? 1 : 101;
    int other(int step) => first + (id - first + step) % 12;
    return {
      ...card(id),
      'synonyms': ['${title.title}: The Practice Years'],
      'description': title.synopsis,
      'source': 'ORIGINAL',
      'season': type == 'ANIME' ? 'FALL' : null,
      'seasonYear': type == 'ANIME' ? 2026 : null,
      'hashtag': '#${title.slug.replaceAll('-', '')}',
      'popularity': 12840 + id * 911,
      'favourites': 1320 + id * 37,
      'startDate': {'year': 2026, 'month': 10, 'day': 3},
      'endDate': {'year': 2026, 'month': 12, 'day': null},
      'trailer': {
        'id': 'practice$id',
        'site': 'youtube',
        'thumbnail': '$origin/media/covers/${title.slug}.jpg',
      },
      'tags': [
        for (final (i, name) in _tags.indexed)
          {
            'name': name,
            'rank': 94 - i * 9,
            'description': 'Has much to do with ${name.toLowerCase()}.',
            'isGeneralSpoiler': false,
            'isMediaSpoiler': i == _tags.length - 1,
          },
      ],
      'rankings': [
        {'rank': id, 'context': 'highest rated', 'year': 2026},
        {'rank': id + 3, 'context': 'most popular all time', 'allTime': true},
      ],
      'stats': {
        'scoreDistribution': [
          for (final (i, amount) in _scores.indexed)
            {'score': (i + 1) * 10, 'amount': amount * (id % 7 + 1)},
        ],
        'statusDistribution': [
          for (final (i, status) in [
            'CURRENT',
            'PLANNING',
            'COMPLETED',
            'DROPPED',
            'PAUSED',
          ].indexed)
            {'status': status, 'amount': _scores[9 - i] * 13},
        ],
      },
      'reviews': {
        'nodes': [
          {
            'summary': 'A small story that stays with you long after the end.',
            'score': 88,
            'siteUrl': 'https://anilist.co/review/$id',
            'user': {'name': 'Mika'},
          },
          {
            'summary': 'Lovely to look at, though the middle takes its time.',
            'score': 71,
            'siteUrl': 'https://anilist.co/review/${id + 1}',
            'user': {'name': 'Jonas'},
          },
        ],
      },
      'characters': characters(1),
      'staff': {
        'edges': [
          {'role': 'Original creator', 'node': _named(200 + id, title.author)},
          {'role': 'Director', 'node': _named(261, 'Sora Aizawa')},
          {'role': 'Music', 'node': _named(262, 'Emil Lindqvist')},
        ],
      },
      'siteUrl': 'https://anilist.co/${type.toLowerCase()}/$id',
      'externalLinks': [
        {
          'site': 'Official Site',
          'url': 'https://example.com/$id',
          'language': 'Japanese',
          'isDisabled': false,
          'type': 'INFO',
        },
        {
          'site': 'Practice TV',
          'url': 'https://example.com/watch/$id',
          'language': null,
          'isDisabled': false,
          'type': 'STREAMING',
        },
      ],
      'studios': {
        'edges': [
          {
            'isMain': true,
            'node': {'name': title.author},
          },
          {
            'isMain': false,
            'node': {'name': 'Practice Committee'},
          },
        ],
      },
      'relations': {
        'edges': [
          ..._story(id),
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

const _tags = ['Friendship', 'Magic', 'Travel', 'Slice of life', 'Lost memory'];
const _scores = [4, 3, 6, 11, 30, 58, 140, 260, 210, 120];
const _cast = [
  'Hana Mori',
  'Ren Takeda',
  'Captain Ito',
  'Yuki',
  'The Lamplighter',
  'Old Bram',
];

Response _json(Object? body, [int status = 200]) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json'},
);
