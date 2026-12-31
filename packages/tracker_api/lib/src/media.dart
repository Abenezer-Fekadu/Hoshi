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
    this.country,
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

  /// The code of where it was made, such as "JP" or "KR".
  final String? country;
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

  /// How many episodes or chapters are out at [now]. Null when nobody says,
  /// which is so for most manga that still run.
  int? releasedAt(DateTime now) {
    if (next case final next?) {
      return next.airsAt.isAfter(now) ? next.number - 1 : next.number;
    }
    return switch (status) {
      AiringStatus.finished => unitCount,
      AiringStatus.upcoming => 0,
      _ => null,
    };
  }

  /// The last one that can have been finished by [now], if that is known.
  int? lastAt(DateTime now) => releasedAt(now) ?? unitCount;

  /// Whether all of it can have been finished by [now].
  bool isOutAt(DateTime now) => switch ((status, releasedAt(now))) {
    (AiringStatus.upcoming, _) => false,
    (AiringStatus.releasing, final out?) =>
      unitCount != null && out >= unitCount!,
    _ => true,
  };
}

/// Everything a catalogue shows on a title's own page.
class CatalogDetails {
  const CatalogDetails({
    required this.media,
    this.description,
    this.webUrl,
    this.trailer,
    this.studios = const [],
    this.producers = const [],
    this.source,
    this.season,
    this.startedOn,
    this.endedOn,
    this.hashtag,
    this.popularity,
    this.favourites,
    this.tags = const [],
    this.rankings = const [],
    this.scores = const [],
    this.audience = const {},
    this.characters = const [],
    this.staff = const [],
    this.reviews = const [],
    this.links = const [],
    this.related = const [],
    this.recommended = const [],
  });

  final CatalogMedia media;
  final String? description;
  final Uri? webUrl;
  final Trailer? trailer;

  /// Who made it, and who else was behind it.
  final List<String> studios;
  final List<String> producers;

  /// What it is based on, such as "Manga" or "Original".
  final String? source;

  /// Such as "Fall 2023".
  final String? season;
  final PartialDate? startedOn;
  final PartialDate? endedOn;
  final String? hashtag;

  /// How many people have it on their list, and how many love it.
  final int? popularity;
  final int? favourites;
  final List<MediaTag> tags;

  /// Such as "#1 highest rated all time", the most telling ones first.
  final List<String> rankings;

  /// How many people gave each score, from 1 to 10. Empty when nobody did.
  final List<int> scores;

  /// How many people have it in each of their lists.
  final Map<ListStatus, int> audience;
  final List<Credit> characters;
  final List<Credit> staff;
  final List<Review> reviews;

  /// Official pages elsewhere, such as where it can be streamed.
  final List<OfficialLink> links;
  final List<RelatedMedia> related;
  final List<CatalogMedia> recommended;
}

/// A video on another site.
typedef Trailer = ({String site, Uri url, RemoteFile? picture});

typedef OfficialLink = ({String name, Uri url, bool streams});

/// A theme of a title. [match] says how well it fits, out of 100.
typedef MediaTag = ({
  String name,
  int match,
  String? description,
  bool isSpoiler,
});

typedef Review = ({String author, String summary, int? score, Uri? url});

/// A date of which only the year may be known.
class PartialDate {
  const PartialDate({this.year, this.month, this.day});

  static const _months = [
    ...['January', 'February', 'March', 'April', 'May', 'June', 'July'],
    ...['August', 'September', 'October', 'November', 'December'],
  ];

  final int? year;
  final int? month;
  final int? day;

  bool get isEmpty => year == null && month == null;

  /// "29 September 2023", "September 2023", "29 September" or "2023".
  @override
  String toString() => [
    if (month != null) ?day,
    if (month != null) _months[(month! - 1).clamp(0, 11)],
    ?year,
  ].join(' ');
}

/// Characters and the people who make a title have the same kind of page.
enum PersonKind { character, staff }

class Person {
  const Person(this.kind, this.id, this.name, {this.picture});

  final PersonKind kind;
  final int id;
  final String name;
  final RemoteFile? picture;
}

/// Somebody's part in a title.
class Credit {
  const Credit(this.person, this.role, {this.voice});

  final Person person;

  /// Such as "Main" or "Director".
  final String role;

  /// Who speaks a character in Japanese.
  final Person? voice;
}

/// Everything about a character, or about somebody who makes titles.
class PersonDetails {
  const PersonDetails({
    required this.person,
    this.nativeName,
    this.otherNames = const [],
    this.description,
    this.facts = const {},
    this.favourites,
    this.webUrl,
    this.voices = const [],
    this.roles = const [],
    this.titles = const [],
  });

  final Person person;
  final String? nativeName;
  final List<String> otherNames;
  final String? description;

  /// Such as "Birthday" and "17 June 1961".
  final Map<String, String> facts;
  final int? favourites;
  final Uri? webUrl;

  /// Who speaks a character. The role is the language.
  final List<Credit> voices;

  /// The characters somebody speaks. The role is the title.
  final List<Credit> roles;

  /// Where they appear or what they worked on, and as what.
  final List<RelatedMedia> titles;
}

class RelatedMedia {
  const RelatedMedia(this.relation, this.media);

  /// Such as "Sequel" or "Side story".
  final String relation;
  final CatalogMedia media;
}

/// One part of a story that goes over several titles.
class SeriesPart {
  const SeriesPart(this.media, {this.startsOn, required this.isMain});

  final CatalogMedia media;
  final PartialDate? startsOn;

  /// Whether it carries the story on, and does not only happen beside it.
  final bool isMain;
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

  bool get isEmpty =>
      status == null &&
      progress == null &&
      volumes == null &&
      score == null &&
      repeats == null &&
      startedOn == null &&
      finishedOn == null &&
      notes == null &&
      isPrivate == null;
}

class ListItem {
  const ListItem(this.media, this.entry, {this.customLists = const {}});

  final CatalogMedia media;
  final ListEntry entry;

  /// The names of the lists the person made at the service that it is on.
  final Set<String> customLists;
}
