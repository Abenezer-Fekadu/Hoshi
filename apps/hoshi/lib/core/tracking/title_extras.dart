import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../providers.dart';
import '../sources/episode_facts.dart';
import 'catalogue_providers.dart';

/// Everything that belongs to the story of a title, in the order it came out.
final seriesProvider = FutureProvider.autoDispose.family<List<SeriesPart>, int>(
  (ref, id) async {
    final parts = await ref.watch(catalogueProvider).series(id);
    ref.keepFor(const Duration(minutes: 30));
    return parts;
  },
);

/// Whether there is more to a title than itself. Saves asking for a series of
/// one.
bool isPartOfSeries(CatalogDetails details) => details.related.any(
  (related) =>
      related.media.type == details.media.type &&
      const {
        'Prequel',
        'Sequel',
        'Parent',
        'Side story',
      }.contains(related.relation),
);

/// A song at the beginning or end of an anime.
@immutable
class ThemeSong {
  const ThemeSong(this.name, {this.artist, this.episodes});

  /// Reads what people write down, such as
  /// `2: "Guren no Yumiya (紅蓮の弓矢)" by Linked Horizon (eps 1-13)`.
  factory ThemeSong.parse(String text) {
    final match = _form.firstMatch(text.trim());
    if (match == null) return ThemeSong(text.trim());
    final rest = match[2]!.trim();
    final episodes = _episodes.firstMatch(rest);
    final artist = (episodes == null ? rest : rest.substring(0, episodes.start))
        .trim()
        .replaceFirst(RegExp(r'^by\s+'), '');
    return ThemeSong(
      match[1]!.trim(),
      artist: artist.isEmpty ? null : artist,
      episodes: episodes?[1],
    );
  }

  static final _form = RegExp(r'^(?:\d+:\s*)?"(.+)"(.*)$');
  static final _episodes = RegExp(
    r'\((?:eps?|episodes?)\.?\s*([^)]+)\)$',
    caseSensitive: false,
  );

  final String name;
  final String? artist;

  /// Such as "1-13".
  final String? episodes;
}

typedef ThemeSongs = ({List<ThemeSong> openings, List<ThemeSong> endings});

@immutable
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

/// Asks Jikan, which reads MyAnimeList, about titles by their number there.
class TitleExtrasService {
  const TitleExtrasService(this._client, this._site);

  final http.Client _client;
  final Uri _site;

  Future<ThemeSongs> songs(int malId) async {
    final data = await _get('anime/$malId/themes');
    List<ThemeSong> read(String name) => [
      for (final text in (data is Map ? data[name] : null) as List? ?? const [])
        if (text is String && text.trim().isNotEmpty) ThemeSong.parse(text),
    ];
    return (openings: read('openings'), endings: read('endings'));
  }

  /// The newest first.
  Future<List<TitleNews>> news(MediaType type, int malId) async {
    final data = await _get('${type.name}/$malId/news');
    return [
      for (final item in data is List ? data : const [])
        if (item case {'title': final String title, 'url': final String url}
            when url.startsWith('https://'))
          TitleNews(
            title,
            link: Uri.parse(url),
            text: '${item['excerpt'] ?? ''}'
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim(),
            at: DateTime.tryParse('${item['date']}')?.toLocal(),
            picture: switch (item['images']) {
              {'jpg': {'image_url': final String picture}}
                  when picture.startsWith('http') =>
                RemoteFile(Uri.parse(picture)),
              _ => null,
            },
          ),
    ];
  }

  Future<Object?> _get(String path) async {
    final answer = await getJson(
      _client,
      _site.replace(path: '${_site.path}/$path'),
    );
    if (answer is! Map) {
      throw const TrackerException('Jikan did not answer. Try again later.');
    }
    return answer['data'];
  }
}

final titleExtrasProvider = Provider<TitleExtrasService>(
  (ref) => TitleExtrasService(ref.watch(httpClientProvider), jikanAddress),
);

final themeSongsProvider = FutureProvider.autoDispose.family<ThemeSongs, int>((
  ref,
  malId,
) async {
  final songs = await ref.watch(titleExtrasProvider).songs(malId);
  ref.keepFor(const Duration(hours: 1));
  return songs;
});

final titleNewsProvider = FutureProvider.autoDispose
    .family<List<TitleNews>, ({MediaType type, int malId})>((ref, title) async {
      final news = await ref
          .watch(titleExtrasProvider)
          .news(title.type, title.malId);
      ref.keepFor(const Duration(minutes: 30));
      return news;
    });
