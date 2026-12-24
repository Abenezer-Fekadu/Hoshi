import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

/// The same title has a different number at every service. AniList knows the
/// numbers of MyAnimeList, which most other services understand.
class MediaIds {
  const MediaIds({required this.anilist, this.mal});

  final int anilist;
  final int? mal;
}

enum TitleLanguage {
  english('English'),
  romaji('Romaji'),
  native('Japanese');

  const TitleLanguage(this.label);

  final String label;
}

class MediaTitles {
  const MediaTitles({
    this.english,
    this.romaji,
    this.native,
    this.synonyms = const [],
  });

  final String? english;
  final String? romaji;
  final String? native;
  final List<String> synonyms;

  /// The name in [language], or the closest thing there is.
  String of(TitleLanguage language) =>
      switch (language) {
        TitleLanguage.english => english ?? romaji ?? native,
        TitleLanguage.romaji => romaji ?? english ?? native,
        TitleLanguage.native => native ?? romaji ?? english,
      } ??
      'Untitled';

  /// Every name, the most common ones first and without repeats.
  List<String> get all =>
      {?english, ?romaji, ?native, ...synonyms}.toList(growable: false);
}

enum AiringStatus {
  releasing('Releasing'),
  finished('Finished'),
  upcoming('Not out yet'),
  hiatus('On hiatus'),
  cancelled('Cancelled');

  const AiringStatus(this.label);

  final String label;
}

class NextEpisode {
  const NextEpisode(this.number, this.airsAt);

  final int number;
  final DateTime airsAt;
}

/// One anime or manga as a catalogue describes it.
class CatalogMedia {
  const CatalogMedia({
    required this.ids,
    required this.type,
    required this.titles,
    this.cover,
    this.banner,
    this.format,
    this.status,
    this.unitCount,
    this.volumeCount,
    this.minutesPerUnit,
    this.score,
    this.year,
    this.genres = const [],
    this.next,
  });

  final MediaIds ids;
  final MediaType type;
  final MediaTitles titles;
  final RemoteFile? cover;
  final RemoteFile? banner;

  /// Such as "TV", "Movie" or "One shot".
  final String? format;
  final AiringStatus? status;

  /// Episodes or chapters in total. Null while that is not known.
  final int? unitCount;

  /// Volumes of a manga in total, if that is known.
  final int? volumeCount;

  /// How long an episode is.
  final int? minutesPerUnit;

  /// The average of everybody's scores, out of 100.
  final int? score;
  final int? year;
  final List<String> genres;
  final NextEpisode? next;
}

/// Everything a catalogue shows on a title's own page.
class CatalogDetails {
  const CatalogDetails({
    required this.media,
    this.description,
    this.studio,
    this.minutesPerEpisode,
    this.webUrl,
    this.links = const [],
    this.related = const [],
    this.recommended = const [],
  });

  final CatalogMedia media;
  final String? description;
  final String? studio;
  final int? minutesPerEpisode;
  final Uri? webUrl;

  /// Official pages elsewhere, such as where it can be streamed.
  final List<({String name, Uri url})> links;
  final List<RelatedMedia> related;
  final List<CatalogMedia> recommended;
}

class RelatedMedia {
  const RelatedMedia(this.relation, this.media);

  /// Such as "Sequel" or "Side story".
  final String relation;
  final CatalogMedia media;
}

enum ListStatus {
  current,
  planning,
  completed,
  paused,
  dropped,
  repeating;

  String label(MediaType type) {
    final anime = type == MediaType.anime;
    return switch (this) {
      current => anime ? 'Watching' : 'Reading',
      planning => 'Planning',
      completed => 'Completed',
      paused => 'Paused',
      dropped => 'Dropped',
      repeating => anime ? 'Rewatching' : 'Rereading',
    };
  }
}

/// A title's place on the person's list.
class ListEntry {
  const ListEntry({
    required this.id,
    required this.status,
    this.progress = 0,
    this.volumes = 0,
    this.score = 0,
    this.repeats = 0,
    this.startedOn,
    this.finishedOn,
    this.notes = '',
    this.isPrivate = false,
    this.updatedAt,
  });

  /// The service's own number for the entry, not for the title.
  final int id;
  final ListStatus status;

  /// Episodes or chapters finished.
  final int progress;

  /// Volumes of a manga finished.
  final int volumes;

  /// Out of 100. Zero means no score.
  final int score;

  /// How often it was watched or read again.
  final int repeats;
  final DateTime? startedOn;
  final DateTime? finishedOn;
  final String notes;

  /// Hidden from everybody else at the service.
  final bool isPrivate;
  final DateTime? updatedAt;
}

/// A date to set, or null to clear it.
typedef DateChange = ({DateTime? date});

/// What to change about a [ListEntry]. Everything that is null stays as it is.
class ListChange {
  const ListChange({
    this.status,
    this.progress,
    this.volumes,
    this.score,
    this.repeats,
    this.startedOn,
    this.finishedOn,
    this.notes,
    this.isPrivate,
  });

  final ListStatus? status;
  final int? progress;
  final int? volumes;
  final int? score;
  final int? repeats;
  final DateChange? startedOn;
  final DateChange? finishedOn;
  final String? notes;
  final bool? isPrivate;
}

class ListItem {
  const ListItem(this.media, this.entry);

  final CatalogMedia media;
  final ListEntry entry;
}
