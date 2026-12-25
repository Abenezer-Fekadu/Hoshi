import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

/// One thing that a filter asks for, and the filters without it.
typedef FilterPart = ({String label, SearchFilters without});

/// Everything that [filters] ask for, in words.
List<FilterPart> describe(SearchFilters filters, MediaType type) {
  Set<T> less<T>(Set<T> set, T value) => {...set}..remove(value);
  return [
    for (final genre in filters.genres)
      (
        label: genre,
        without: filters.copyWith(genres: less(filters.genres, genre)),
      ),
    for (final tag in filters.tags)
      (label: tag, without: filters.copyWith(tags: less(filters.tags, tag))),
    for (final genre in filters.withoutGenres)
      (
        label: 'No $genre',
        without: filters.copyWith(
          withoutGenres: less(filters.withoutGenres, genre),
        ),
      ),
    for (final tag in filters.withoutTags)
      (
        label: 'No $tag',
        without: filters.copyWith(withoutTags: less(filters.withoutTags, tag)),
      ),
    for (final format in filters.formats)
      (
        label: format.label,
        without: filters.copyWith(formats: less(filters.formats, format)),
      ),
    for (final status in filters.statuses)
      (
        label: status.label,
        without: filters.copyWith(statuses: less(filters.statuses, status)),
      ),
    if (filters.season case final season?)
      (label: season.label, without: filters.copyWith(season: (null,))),
    if (filters.fromYear != null || filters.toYear != null)
      (
        label: yearsLabel(filters.fromYear, filters.toYear),
        without: filters.copyWith(years: (null, null)),
      ),
    if (filters.minScore case final score?)
      (label: 'At least $score%', without: filters.copyWith(minScore: (null,))),
    if (filters.minUnits != null || filters.maxUnits != null)
      (
        label:
            '${rangeWords(filters.minUnits, filters.maxUnits)} '
            '${type == MediaType.anime ? 'episodes' : 'chapters'}',
        without: filters.copyWith(units: (null, null)),
      ),
    if (filters.country case final country?)
      (
        label: 'From ${country.label}',
        without: filters.copyWith(country: (null,)),
      ),
    for (final origin in filters.origins)
      (
        label: 'Source: ${origin.label.toLowerCase()}',
        without: filters.copyWith(origins: less(filters.origins, origin)),
      ),
  ];
}

String yearsLabel(int? from, int? to) => switch ((from, to)) {
  (null, null) => 'Any year',
  (final from?, null) => 'Since $from',
  (null, final to?) => 'Until $to',
  (final from?, final to?) when from == to => '$from',
  (final from?, final to?) => '$from to $to',
};

String rangeWords(int? from, int? to) => switch ((from, to)) {
  (null, null) => 'Any number of',
  (final from?, null) => '$from or more',
  (null, final to?) => 'Up to $to',
  (final from?, final to?) => '$from to $to',
};
