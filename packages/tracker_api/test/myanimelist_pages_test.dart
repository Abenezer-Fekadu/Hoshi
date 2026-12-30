import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

String _page(String content) =>
    '<html><body><div id="contentWrapper">$content</div></body></html>';

void main() {
  test('reads songs the way people write them', () {
    void reads(String text, String name, String? artist, String? episodes) {
      final song = ThemeSong.parse(text);
      expect(
        (song.name, song.artist, song.episodes),
        (name, artist, episodes),
        reason: text,
      );
    }

    reads(
      '1: "Guren no Yumiya (紅蓮の弓矢)" by Linked Horizon (eps 1-13)',
      'Guren no Yumiya (紅蓮の弓矢)',
      'Linked Horizon',
      '1-13',
    );
    reads('"Lamp" by A "B" C (ep 4)', 'Lamp" by A "B', 'C', '4');
    reads('"Lamp" by A (eps eps 1-6)', 'Lamp', 'A', '1-6');
    reads('"Lamp" by A (eps ep 7)', 'Lamp', 'A', '7');
    reads('"Row"', 'Row', null, null);
    reads('No quotes at all', 'No quotes at all', null, null);
  });

  test('reads the songs on the page of an anime', () {
    final (:songs, :news) = MyAnimeListPages.readTitle(
      _page('''
<div class="theme-songs js-theme-songs opnening"><table><tr>
  <td width="8%"><audio></audio></td>
  <td width="84%"><a href="javascript:x()"><span class="theme-song-title">"The Rumbling"</span></a><span class="theme-song-artist"> by SiM</span>
    <input type="hidden" id="spotify_url_1" value="https://open.spotify.com/track/5" />
    <input type="hidden" id="youtube_url_1" value="https://music.youtube.com/watch?v=OB&amp;feature=share" /></td>
  <td width="8%"><a href="/video"></a></td>
</tr></table></div>
<div class="theme-songs js-theme-songs ending"><table><tr>
  <td></td>
  <td><span class="theme-song-index">2:</span>&nbsp;"Akuma no Ko (Instrumental) (悪魔の子 (Instrumental))"<span class="theme-song-artist"> by Ai Higuchi (ヒグチアイ)</span>&nbsp;<span class="theme-song-episode">(eps ep 7)</span>
    <input type="hidden" id="youtube_url_2" value="" /></td>
</tr></table></div>'''),
    );
    expect(news, isEmpty);
    final opening = songs.openings.single, ending = songs.endings.single;
    expect((opening.name, opening.artist), ('The Rumbling', 'SiM'));
    expect('${opening.link}', contains('watch?v=OB&feature=share'));
    expect(ending.name, 'Akuma no Ko (Instrumental) (悪魔の子 (Instrumental))');
    expect((ending.artist, ending.episodes), ('Ai Higuchi (ヒグチアイ)', '7'));
    expect(ending.link, isNull);
  });

  test('reads the news about a title', () {
    final news = MyAnimeListPages.readNews(
      _page(
        '''
<p class="spaceit">Not news</p>
<div class="clearfix"><div class="picSurround"><a href="/news/6"><img src="https://cdn.myanimelist.net/images/spacer.gif" data-src="https://cdn.myanimelist.net/r/50x78/s/common/a.jpeg?s=6d"></a></div><p class="spaceit"><a href="/news/6"><strong>Releases &amp; more</strong></a></p>
<div class="clearfix"><p>Here are the
 releases...<a href="/news/6">read more</a></p></div>
<p class="lightLink spaceit">Mar 10, 2023 12:40 PM by <a href="/profile/A">A</a> | <a href="/forum/">Discuss</a></p></div>''',
      ),
    ).single;
    expect(news.title, 'Releases & more');
    expect('${news.link}', 'https://myanimelist.net/news/6');
    expect(news.text, 'Here are the releases...');
    expect(news.at, DateTime(2023, 3, 10));
    expect(
      '${news.picture!.url}',
      'https://cdn.myanimelist.net/s/common/a.jpeg',
    );
  });

  test('reads days without a year', () {
    DateTime? day(String text) =>
        MyAnimeListPages.readNewsDay(text, now: DateTime(2027, 1, 3, 9));
    expect(day('Jan 2, 5:01 AM'), DateTime(2027, 1, 2));
    expect(day('Dec 27, 5:01 AM'), DateTime(2026, 12, 27));
    expect(day('Yesterday, 3:00 PM')?.day, 2);
    expect(day('5 hours ago')?.hour, 4);
    expect(day('soon'), isNull);
  });

  test('reads which episodes are filler', () {
    final marks = MyAnimeListPages.readEpisodes(
      _page('''
<table>
<tr class="episode-list-data"><td class="episode-number nowrap" data-raw="25">25</td><td class="episode-title">Filler talk</td></tr>
<tr class="episode-list-data"><td class="episode-number nowrap" data-raw="26">26</td><td><span class="fl-r icon-episode-type-bg">Recap</span></td></tr>
<tr class="episode-list-data"><td class="episode-number nowrap" data-raw="97">97</td><td><span class="fl-r icon-episode-type-bg">Filler</span></td></tr>
</table>'''),
    );
    expect(marks.filler, {97});
    expect(marks.recaps, {26});
    expect(marks.count, 3);
  });

  test(
    'asks twice when it has to, and never takes another page for one',
    () async {
      final asked = <String>[];
      var answers = <http.Response>[];
      final pages = MyAnimeListPages(
        MockClient((request) async {
          asked.add('${request.url}');
          return answers.removeAt(0);
        }),
        pause: Duration.zero,
      );
      answers = [http.Response('', 504), http.Response(_page(''), 200)];
      expect(await pages.news(MediaType.manga, 7), isEmpty);
      expect(asked, List.filled(2, 'https://myanimelist.net/manga/7/_/news'));

      Future<String> fails(List<http.Response> with_) async {
        asked.clear();
        answers = with_;
        try {
          await pages.episodes(20, page: 2);
        } on TrackerException catch (error) {
          return error.message;
        }
        return 'worked';
      }

      final down = [http.Response('', 503), http.Response('', 503)];
      expect(await fails(down), 'MyAnimeList did not answer.');
      expect(
        asked.last,
        'https://myanimelist.net/anime/20/_/episode?offset=200',
      );
      expect(
        await fails([http.Response('', 404)]),
        'MyAnimeList has no page about this.',
      );
      expect(
        await fails([http.Response('<p>Are you a robot?</p>', 200)]),
        'MyAnimeList sent a page that Hoshi cannot read.',
      );
      expect(asked, hasLength(1));
    },
  );
}
