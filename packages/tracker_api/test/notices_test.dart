import 'package:test/test.dart';
import 'package:tracker_api/src/anilist/parsing.dart';
import 'package:tracker_api/src/myanimelist/news.dart';
import 'package:tracker_api/tracker_api.dart';

void main() {
  test('reads the news feed', () {
    final news = parseNews(
      '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/"><channel>
<title>News</title>
<item><guid>https://myanimelist.net/news/1</guid>
<title>&#039;Hotaru&#039; Announced</title>
<description>Yuushi&amp;#039;s novel &amp;amp; more</description>
<media:thumbnail>https://cdn.myanimelist.net/a.jpeg</media:thumbnail>
<pubDate>Fri, 25 Dec 2026 07:30:34 -0800</pubDate>
<link>https://myanimelist.net/news/1</link></item>
<item><title>No date</title></item>
</channel></rss>'''
          .trim(),
    );
    final Notice(:title, :text, :at, :picture, :kind) = news.single;
    expect((title, text), ("'Hotaru' Announced", "Yuushi's novel & more"));
    expect(at.toUtc(), DateTime.utc(2026, 12, 25, 15, 30, 34));
    expect('${picture!.url}', endsWith('a.jpeg'));
    expect(kind, NoticeKind.news);
  });

  test('reads notifications of AniList', () {
    final notices = parseNotices({
      'Page': {
        'notifications': [
          {
            'id': 1,
            'context': ' was recently added to the site.',
            'createdAt': 1798212462,
            'media': {
              'id': 5,
              'type': 'ANIME',
              'title': {'romaji': 'Second Season'},
              'siteUrl': 'https://anilist.co/anime/5',
            },
          },
          {
            'id': 2,
            'context': ' liked your activity.',
            'createdAt': 1798212462,
            'activityId': 9,
            'user': {'name': 'Mika'},
          },
          {
            'id': 3,
            'context': ' was deleted from the site.',
            'reason': 'Duplicate',
            'createdAt': 1798212462,
            'deletedMediaTitle': 'Gone',
          },
          <String, Object?>{},
        ],
      },
    });
    expect(notices.map((n) => n.title), [
      'Second Season',
      'Mika liked your activity.',
      'Gone',
    ]);
    expect(notices.first.text, 'Was recently added to the site.');
    expect(notices.first.media!.ids.anilist, 5);
    expect('${notices[1].link}', 'https://anilist.co/activity/9');
    expect(notices.last.text, 'Was deleted from the site. Duplicate');
  });
}
