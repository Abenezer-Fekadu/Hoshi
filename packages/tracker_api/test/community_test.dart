import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

void main() {
  late Map<String, Object?> sent;
  AniList answering(Map<String, Object?> data) => AniList(
    MockClient((request) async {
      sent = (jsonDecode(request.body) as Map).cast();
      return http.Response.bytes(utf8.encode(jsonEncode({'data': data})), 200);
    }),
  );
  const user = {
    'id': 5,
    'name': 'Mika',
    'avatar': {'large': 'https://img.example/a.png'},
  };

  test('reads what people did, without what cannot be shown', () async {
    Map<String, Object?> media({bool adult = false}) => {
      'id': 9,
      'type': 'ANIME',
      'title': {'romaji': 'Show'},
      'isAdult': adult,
    };
    final stories = await answering({
      'Page': {
        'activities': [
          {
            'id': 3,
            'status': 'watched episode',
            'progress': '3 - 4',
            'createdAt': 100,
            'likeCount': 2,
            'isLiked': true,
            'user': user,
            'media': media(),
          },
          {
            'id': 2,
            'text':
                '<p>Look<br>here</p>'
                '<span class="markdown_spoiler"><span>He dies</span></span>'
                '<img src="https://img.example/p.png">',
            'createdAt': 90,
            'user': user,
          },
          {
            'id': 1,
            'status': 'completed',
            'createdAt': 80,
            'user': user,
            'media': media(adult: true),
          },
          {'id': 0, 'text': ' ', 'createdAt': 70, 'user': user},
          <String, Object?>{},
        ],
      },
    }).stories('t', since: DateTime.fromMillisecondsSinceEpoch(50000));
    expect(sent['variables'], {'since': 50});
    expect(sent['query'], contains('isFollowing: true'));
    expect([for (final story in stories) story.id], [3, 2]);
    expect(stories.first.text, 'Watched episode 3 - 4');
    expect(stories.first.isLiked, isTrue);
    expect(stories.last.text, 'Look\nhere\n[spoiler]');
    expect(stories.last.picture?.url.path, '/p.png');
  });

  test('reads a profile', () async {
    final profile = await answering({
      'User': {
        ...user,
        'about': '<p>Hi</p>',
        'createdAt': 1600000000,
        'isFollowing': true,
        'statistics': {
          'anime': {
            'count': 4,
            'episodesWatched': 50,
            'minutesWatched': 1200,
            'meanScore': 71.5,
            'genres': [
              {'genre': 'Drama', 'count': 3},
            ],
          },
          'manga': {'count': 0, 'chaptersRead': 0, 'meanScore': 0},
        },
        'favourites': null,
      },
    }).profile('t', id: 5);
    expect(profile.about, 'Hi');
    expect(profile.anime?.meanScore, 71.5);
    expect(profile.manga?.meanScore, isNull);
    expect(profile.genres.single.name, 'Drama');
    expect(profile.isFollowed, isTrue);
    expect(profile.favouriteAnime, isEmpty);
  });

  test('chapter 0 only begins something', () {
    final today = DateTime(2026, 2, 3);
    ListChange? of(ListEntry? entry) =>
        advance((entry: entry, unitCount: 10), 0, today: today);
    expect(of(null)?.status, ListStatus.current);
    expect(of(null)?.progress, 0);
    expect(
      of(const ListEntry(id: 1, status: ListStatus.planning))?.status,
      ListStatus.current,
    );
    expect(of(const ListEntry(id: 1, status: ListStatus.current)), isNull);
    expect(of(const ListEntry(id: 1, status: ListStatus.completed)), isNull);
  });
}
