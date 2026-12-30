import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart'
    show MediaType, RemoteFile, readDate;

import '../exceptions.dart';

/// A song at the beginning or end of an anime.
class ThemeSong {
  const ThemeSong(this.name, {this.artist, this.episodes, this.link});

  /// Reads what people write down, such as
  /// `2: "Guren no Yumiya (紅蓮の弓矢)" by Linked Horizon (eps 1-13)`.
  factory ThemeSong.parse(String text, {Uri? link}) {
    final match = _form.firstMatch(text.trim());
    if (match == null) return ThemeSong(text.trim(), link: link);
    final rest = match[2]!.trim();
    final episodes = _episodes.firstMatch(rest);
    final artist = (episodes == null ? rest : rest.substring(0, episodes.start))
        .trim()
        .replaceFirst(RegExp(r'^by\s+'), '');
    return ThemeSong(
      match[1]!.trim(),
      artist: artist.isEmpty ? null : artist,
      episodes: episodes?[1],
      link: link,
    );
  }

  static final _form = RegExp(r'^(?:\d+:\s*)?"(.+)"(.*)$');

  // The site itself writes "(eps eps 1-6)".
  static final _episodes = RegExp(
    r'\((?:(?:eps?|episodes?)\.?\s*)+([^)]+)\)$',
    caseSensitive: false,
  );

  final String name;
  final String? artist;

  /// Such as "1-13".
  final String? episodes;

  /// Where to listen to it.
  final Uri? link;
}

typedef ThemeSongs = ({List<ThemeSong> openings, List<ThemeSong> endings});

class TitleNews {
  const TitleNews(
    this.title, {
    required this.link,
    this.text = '',
    this.at,
    this.picture,
  });

  final String title;
  final Uri link;
  final String text;
  final DateTime? at;
  final RemoteFile? picture;
}

/// What the page of a title says that is not known otherwise.
typedef TitlePage = ({ThemeSongs songs, List<TitleNews> news});

/// Which episodes are no part of the story, by their number.
typedef EpisodeMarks = ({Set<int> filler, Set<int> recaps, int count});

/// Reads what MyAnimeList only has on its pages and not in its interface for
/// apps: songs, the news about one title, and which episodes are filler.
///
/// The service that used to do this for everybody, Jikan, closed in 2026.
class MyAnimeListPages {
  MyAnimeListPages(
    this._client, {
    Uri? site,
    this.pause = const Duration(seconds: 1),
  }) : _site = site ?? Uri.parse('https://myanimelist.net');

  static const _patience = Duration(seconds: 15);

  /// On each page of a list of episodes.
  static const episodesOnPage = 100;

  final http.Client _client;
  final Uri _site;

  /// Before it asks a second time.
  final Duration pause;

  /// Its songs, and the first two of its news.
  Future<TitlePage> title(MediaType type, int id) =>
      _read('${type.name}/$id', readTitle);

  /// The newest first.
  Future<List<TitleNews>> news(MediaType type, int id) =>
      _read('${type.name}/$id/_/news', readNews);

  /// [page] begins with 0. A long series has several.
  Future<EpisodeMarks> episodes(int id, {int page = 0}) => _read(
    'anime/$id/_/episode',
    readEpisodes,
    query: page == 0 ? null : {'offset': '${page * episodesOnPage}'},
  );

  Future<T> _read<T>(
    String path,
    T Function(String page) read, {
    Map<String, String>? query,
  }) async {
    final url = _site.replace(
      path: '${_site.path}/$path',
      queryParameters: query,
    );
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await _client
            .get(url, headers: const {'user-agent': 'Hoshi'})
            .timeout(_patience);
        if (response.statusCode != 200) {
          throw _Refused(response.statusCode);
        }
        final page = utf8.decode(response.bodyBytes, allowMalformed: true);
        // These pages are large enough to make an animation stutter.
        return await Isolate.run(() => read(page));
      } on Exception catch (error) {
        final again = error is! _Refused || error.status >= 500;
        if (attempt < 2 && again && error is! FormatException) {
          await Future<void>.delayed(pause);
          continue;
        }
        throw TrackerException(
          error is _Refused && error.status == 404
              ? 'MyAnimeList has no page about this.'
              : error is FormatException
              ? 'MyAnimeList sent a page that Hoshi cannot read.'
              : 'MyAnimeList did not answer.',
          temporary: again,
          cause: error,
        );
      }
    }
  }

  /// Every page of the site has it. What has none is a question whether
  /// somebody is a robot, or an error.
  static Document _document(String page) {
    final document = parse(page);
    if (document.getElementById('contentWrapper') == null) {
      throw const FormatException('Not a page of MyAnimeList');
    }
    return document;
  }

  static TitlePage readTitle(String page) {
    final document = _document(page);
    return (songs: _songs(document), news: _news(document));
  }

  static ThemeSongs _songs(Document document) {
    List<ThemeSong> of(bool Function(Set<String> classes) wanted) => [
      for (final part in document.querySelectorAll('.theme-songs'))
        if (wanted(part.classes))
          for (final cell in part.querySelectorAll('td'))
            if (cell.querySelector('.theme-song-artist') != null)
              ThemeSong.parse(
                _plain(cell.text),
                link: _https(
                  cell
                      .querySelector('input[id^="youtube_url"]')
                      ?.attributes['value'],
                ),
              ),
    ];
    return (
      // The site spells the class of the openings "opnening".
      openings: of((classes) => !classes.contains('ending')),
      endings: of((classes) => classes.contains('ending')),
    );
  }

  static List<TitleNews> readNews(String page) => _news(_document(page));

  static List<TitleNews> _news(Document document) {
    final found = <TitleNews>[];
    for (final heading in document.querySelectorAll('p.spaceit')) {
      final anchor = heading.querySelector('a[href*="/news/"]');
      final link = _https(anchor?.attributes['href']);
      final title = _plain(anchor?.text ?? '');
      final item = heading.parent;
      if (link == null || title.isEmpty || item == null) continue;
      // Not with a selector: the item itself is such a part of the page too.
      final text = item.children
          .where((child) => child.classes.contains('clearfix'))
          .firstOrNull
          ?.querySelector('p');
      text?.querySelector('a[href*="/news/"]')?.remove();
      final about = _plain(item.querySelector('p.lightLink')?.text ?? '');
      final picture = item.querySelector('img')?.attributes;
      found.add(
        TitleNews(
          title,
          link: link,
          text: _plain(text?.text ?? ''),
          at: readNewsDay(about.split(' by ').first),
          picture: switch (_https(picture?['data-src'] ?? picture?['src'])) {
            final url? => RemoteFile(_large(url)),
            _ => null,
          },
        ),
      );
    }
    return found;
  }

  static EpisodeMarks readEpisodes(String page) {
    final filler = <int>{}, recaps = <int>{};
    final rows = _document(page).querySelectorAll('tr.episode-list-data');
    for (final row in rows) {
      final number = int.tryParse(
        row.querySelector('.episode-number')?.attributes['data-raw'] ?? '',
      );
      if (number == null) continue;
      switch (_plain(row.querySelector('.icon-episode-type-bg')?.text ?? '')) {
        case 'Filler':
          filler.add(number);
        case 'Recap':
          recaps.add(number);
      }
    }
    return (filler: filler, recaps: recaps, count: rows.length);
  }

  /// "Mar 10, 2023 12:40 PM", "Dec 27, 5:01 AM" of this year, or "Yesterday,
  /// 3:00 PM".
  static DateTime? readNewsDay(String text, {DateTime? now}) {
    final today = now ?? DateTime.now();
    if (readDate(text, now: today) case final day?) return day;
    final day = RegExp(r'^([A-Z][a-z]{2} \d{1,2})\b').firstMatch(text)?[1];
    if (day == null) return null;
    final found = readDate('$day, ${today.year}');
    // The site is a day behind some places at New Year.
    return found != null && found.isAfter(today.add(const Duration(days: 2)))
        ? readDate('$day, ${today.year - 1}')
        : found;
  }

  static String _plain(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  static Uri? _https(String? text) {
    if (text == null || text.isEmpty) return null;
    final url = Uri.tryParse(text);
    if (url == null) return null;
    final whole = Uri.https('myanimelist.net').resolveUri(url);
    return whole.isScheme('https') ? whole : null;
  }

  /// `/r/50x78/` in an address makes a picture small, and its signature is
  /// only for that size.
  static Uri _large(Uri url) {
    final path = url.path.replaceFirst(RegExp(r'^/r/\d+x\d+/'), '/');
    return path == url.path ? url : Uri.https(url.host, path);
  }
}

class _Refused implements Exception {
  const _Refused(this.status);

  final int status;

  @override
  String toString() => 'HTTP $status';
}
