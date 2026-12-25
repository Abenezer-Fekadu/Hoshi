import 'dart:convert';

import 'package:source_api/source_api.dart' show MediaType;
import 'package:test/test.dart';
import 'package:tracker_api/src/anilist/queries.dart';
import 'package:tracker_api/tracker_api.dart';

const _all = SearchFilters(
  genres: {'Mecha', 'Say "hi"'},
  withoutGenres: {'Romance'},
  tags: {'Idol'},
  withoutTags: {'Kids'},
  formats: {MediaFormat.tv, MediaFormat.manga},
  statuses: {AiringStatus.upcoming},
  origins: {MediaOrigin.lightNovel},
  season: MediaSeason.winter,
  country: MediaCountry.japan,
  fromYear: 2010,
  toYear: 2012,
  minScore: 70,
  minUnits: 12,
  maxUnits: 26,
  order: SearchOrder.score,
);

void main() {
  test('asks AniList for exactly what was chosen', () {
    expect(
      searchArguments(_all, MediaType.anime, hasWords: false),
      r'genre_in: ["Mecha","Say \"hi\""], genre_not_in: ["Romance"], '
      'tag_in: ["Idol"], tag_not_in: ["Kids"], format_in: [TV], '
      'status_in: [NOT_YET_RELEASED], source_in: [LIGHT_NOVEL], '
      'season: WINTER, startDate_greater: 20099999, '
      'startDate_lesser: 20130000, countryOfOrigin: "JP", '
      'averageScore_greater: 69, episodes_greater: 11, episodes_lesser: 27, '
      'sort: [SCORE_DESC]',
    );
    // Without what manga do not have.
    final manga = searchArguments(_all, MediaType.manga, hasWords: true);
    expect(manga, contains('format_in: [MANGA]'));
    expect(manga, contains('chapters_greater: 11'));
    expect(manga, isNot(anyOf(contains('season'), contains('source_in'))));
    // A season belongs to one year, also when it began in December.
    expect(
      searchArguments(
        const SearchFilters(
          season: MediaSeason.winter,
          fromYear: 2026,
          toYear: 2026,
        ),
        MediaType.anime,
        hasWords: false,
      ),
      'season: WINTER, seasonYear: 2026, sort: [POPULARITY_DESC]',
    );
    expect(
      searchArguments(const SearchFilters(), MediaType.anime, hasWords: true),
      'sort: [SEARCH_MATCH]',
    );
  });

  test('filters survive being stored', () {
    final json = jsonDecode(jsonEncode(_all.toJson())) as Map<String, Object?>;
    expect(SearchFilters.fromJson(json), _all);
    expect(_all.count, 14);
    expect(const SearchFilters().toJson(), isEmpty);
    expect(
      SearchFilters.fromJson({
        'genres': 'Action',
        'formats': ['tv', 'hologram'],
        'order': 'loudest',
        'minScore': 'many',
      }),
      const SearchFilters(formats: {MediaFormat.tv}),
    );
    // The order of choosing makes no difference.
    expect(
      const SearchFilters(genres: {'A', 'B'}),
      const SearchFilters(genres: {'B', 'A'}),
    );
  });

  test('knows what is out', () {
    final now = DateTime(2026, 12, 25);
    CatalogMedia media(AiringStatus status, int? count, [NextEpisode? next]) =>
        CatalogMedia(
          ids: const MediaIds(anilist: 1),
          type: MediaType.anime,
          titles: const MediaTitles(english: 'Clover'),
          status: status,
          unitCount: count,
          next: next,
        );
    final soon = NextEpisode(13, now.add(const Duration(days: 1)));
    final just = NextEpisode(13, now.subtract(const Duration(minutes: 5)));
    for (final (title, out, last, isOut) in [
      (media(AiringStatus.releasing, 13, soon), 12, 12, false),
      // The list was loaded before it came out.
      (media(AiringStatus.releasing, 13, just), 13, 13, true),
      (media(AiringStatus.releasing, null, soon), 12, 12, false),
      // Nobody says, so nothing is held back.
      (media(AiringStatus.releasing, 13), null, 13, true),
      (media(AiringStatus.releasing, null), null, null, true),
      (media(AiringStatus.finished, 13), 13, 13, true),
      (media(AiringStatus.upcoming, 13), 0, 0, false),
    ]) {
      expect(
        (title.releasedAt(now), title.lastAt(now), title.isOutAt(now)),
        (out, last, isOut),
      );
    }
  });
}
