import 'dart:convert';

import 'package:source_api/source_api.dart' show MediaType;

import 'media.dart';

enum MediaFormat {
  tv('TV', 'TV series', MediaType.anime),
  tvShort('TV_SHORT', 'TV short', MediaType.anime),
  movie('MOVIE', 'Film', MediaType.anime),
  ona('ONA', 'Web series', MediaType.anime),
  ova('OVA', 'OVA', MediaType.anime),
  special('SPECIAL', 'Special', MediaType.anime),
  music('MUSIC', 'Music video', MediaType.anime),
  manga('MANGA', 'Series', MediaType.manga),
  oneShot('ONE_SHOT', 'One shot', MediaType.manga),
  novel('NOVEL', 'Light novel', MediaType.manga);

  const MediaFormat(this.code, this.label, this.type);

  final String code;
  final String label;
  final MediaType type;
}

enum MediaSeason {
  winter('Winter'),
  spring('Spring'),
  summer('Summer'),
  fall('Fall');

  const MediaSeason(this.label);

  final String label;
}

enum MediaCountry {
  japan('JP', 'Japan'),
  korea('KR', 'South Korea'),
  china('CN', 'China'),
  taiwan('TW', 'Taiwan');

  const MediaCountry(this.code, this.label);

  final String code;
  final String label;
}

/// What an anime is based on.
enum MediaOrigin {
  original('ORIGINAL', 'Original'),
  manga('MANGA', 'Manga'),
  lightNovel('LIGHT_NOVEL', 'Light novel'),
  webNovel('WEB_NOVEL', 'Web novel'),
  visualNovel('VISUAL_NOVEL', 'Visual novel'),
  game('VIDEO_GAME', 'Game');

  const MediaOrigin(this.code, this.label);

  final String code;
  final String label;
}

enum SearchOrder {
  /// The best match for the words, or the most popular without any.
  relevance('Best match'),
  popular('Most popular'),
  trending('Trending'),
  score('Highest rated'),
  loved('Most loved'),
  newest('Newest'),
  oldest('Oldest'),
  name('Name');

  const SearchOrder(this.label);

  final String label;
}

/// A theme of titles that can be searched for. [group] is what it belongs to,
/// such as "Setting" or "Cast".
typedef TagInfo = ({String name, String group, String? description});

/// The genres that every title has some of.
const knownGenres = [
  ...['Action', 'Adventure', 'Comedy', 'Drama', 'Ecchi', 'Fantasy', 'Horror'],
  ...['Mahou Shoujo', 'Mecha', 'Music', 'Mystery', 'Psychological', 'Romance'],
  ...['Sci-Fi', 'Slice of Life', 'Sports', 'Supernatural', 'Thriller'],
];

/// What titles have to be like. Two with the same content are equal.
class SearchFilters {
  const SearchFilters({
    this.genres = const {},
    this.withoutGenres = const {},
    this.tags = const {},
    this.withoutTags = const {},
    this.formats = const {},
    this.statuses = const {},
    this.origins = const {},
    this.season,
    this.country,
    this.fromYear,
    this.toYear,
    this.minScore,
    this.minUnits,
    this.maxUnits,
    this.order = SearchOrder.relevance,
  });

  /// Reads what [toJson] wrote. Anything unknown is left out.
  factory SearchFilters.fromJson(Map<String, Object?> json) {
    Set<String> words(String key) => switch (json[key]) {
      final List<Object?> list => {...list.whereType<String>()},
      _ => const {},
    };
    Set<T> several<T extends Enum>(String key, List<T> values) => {
      for (final name in words(key)) ?values.asNameMap()[name],
    };
    T? one<T extends Enum>(String key, List<T> values) =>
        values.asNameMap()[json[key]];
    int? number(String key) => switch (json[key]) {
      final int number => number,
      _ => null,
    };
    return SearchFilters(
      genres: words('genres'),
      withoutGenres: words('withoutGenres'),
      tags: words('tags'),
      withoutTags: words('withoutTags'),
      formats: several('formats', MediaFormat.values),
      statuses: several('statuses', AiringStatus.values),
      origins: several('origins', MediaOrigin.values),
      season: one('season', MediaSeason.values),
      country: one('country', MediaCountry.values),
      fromYear: number('fromYear'),
      toYear: number('toYear'),
      minScore: number('minScore'),
      minUnits: number('minUnits'),
      maxUnits: number('maxUnits'),
      order: one('order', SearchOrder.values) ?? SearchOrder.relevance,
    );
  }

  /// Titles need all of these, and none of those [withoutGenres].
  final Set<String> genres;
  final Set<String> withoutGenres;
  final Set<String> tags;
  final Set<String> withoutTags;

  /// Titles need one of these, if there are any.
  final Set<MediaFormat> formats;
  final Set<AiringStatus> statuses;
  final Set<MediaOrigin> origins;
  final MediaSeason? season;
  final MediaCountry? country;

  /// When it began, both years included.
  final int? fromYear;
  final int? toYear;

  /// Out of 100.
  final int? minScore;

  /// Episodes or chapters in total, both included.
  final int? minUnits;
  final int? maxUnits;
  final SearchOrder order;

  /// How many things are asked for. The order is not one of them.
  int get count =>
      genres.length +
      withoutGenres.length +
      tags.length +
      withoutTags.length +
      formats.length +
      statuses.length +
      origins.length +
      [
        season,
        country,
        fromYear ?? toYear,
        minScore,
        minUnits ?? maxUnits,
      ].nonNulls.length;

  /// Null in a record clears what is there.
  SearchFilters copyWith({
    Set<String>? genres,
    Set<String>? withoutGenres,
    Set<String>? tags,
    Set<String>? withoutTags,
    Set<MediaFormat>? formats,
    Set<AiringStatus>? statuses,
    Set<MediaOrigin>? origins,
    (MediaSeason?,)? season,
    (MediaCountry?,)? country,
    (int?, int?)? years,
    (int?,)? minScore,
    (int?, int?)? units,
    SearchOrder? order,
  }) => SearchFilters(
    genres: genres ?? this.genres,
    withoutGenres: withoutGenres ?? this.withoutGenres,
    tags: tags ?? this.tags,
    withoutTags: withoutTags ?? this.withoutTags,
    formats: formats ?? this.formats,
    statuses: statuses ?? this.statuses,
    origins: origins ?? this.origins,
    season: season == null ? this.season : season.$1,
    country: country == null ? this.country : country.$1,
    fromYear: years == null ? fromYear : years.$1,
    toYear: years == null ? toYear : years.$2,
    minScore: minScore == null ? this.minScore : minScore.$1,
    minUnits: units == null ? minUnits : units.$1,
    maxUnits: units == null ? maxUnits : units.$2,
    order: order ?? this.order,
  );

  Map<String, Object?> toJson() {
    List<String>? words(Set<String> set) =>
        set.isEmpty ? null : (set.toList()..sort());
    List<String>? names(Set<Enum> set) => words({for (final e in set) e.name});
    return {
      'genres': ?words(genres),
      'withoutGenres': ?words(withoutGenres),
      'tags': ?words(tags),
      'withoutTags': ?words(withoutTags),
      'formats': ?names(formats),
      'statuses': ?names(statuses),
      'origins': ?names(origins),
      'season': ?season?.name,
      'country': ?country?.name,
      'fromYear': ?fromYear,
      'toYear': ?toYear,
      'minScore': ?minScore,
      'minUnits': ?minUnits,
      'maxUnits': ?maxUnits,
      if (order != SearchOrder.relevance) 'order': order.name,
    };
  }

  String get _text => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is SearchFilters && other._text == _text;

  @override
  int get hashCode => _text.hashCode;
}
