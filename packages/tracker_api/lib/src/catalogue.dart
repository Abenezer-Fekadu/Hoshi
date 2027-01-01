import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import 'exceptions.dart';
import 'media.dart';
import 'search.dart';

/// Ready-made lists to look around in.
enum Shelf {
  trending,

  /// Anime of the current season. For manga, whatever is being published.
  current,
  airing,
  upcoming,
  popular,
  best,
  series,
  movies,
  korean;

  /// Those that make sense for [type], in the order they are shown.
  static List<Shelf> of(MediaType type) => type == MediaType.anime
      ? const [trending, current, airing, upcoming, popular, series, movies]
      : const [trending, current, upcoming, popular, best, korean];

  String label(MediaType type) => switch (this) {
    trending => 'Trending now',
    current => type == MediaType.anime ? 'This season' : 'Being published',
    airing => 'Top airing',
    upcoming => 'Coming up',
    popular => 'All-time favourites',
    best => 'Highest rated',
    series => 'Top series',
    movies => 'Top movies',
    korean => 'Popular from Korea',
  };
}

class CatalogPage {
  const CatalogPage(this.media, {required this.hasNextPage});

  final List<CatalogMedia> media;
  final bool hasNextPage;
}

class CreditPage {
  const CreditPage(this.credits, {required this.hasNextPage});

  final List<Credit> credits;
  final bool hasNextPage;
}

/// One episode and the moment it is shown for the first time.
class Airing {
  const Airing(this.media, this.episode, this.at);

  final CatalogMedia media;
  final int episode;
  final DateTime at;
}

/// A place to find anime and manga. Works without signing in. Every method
/// throws [TrackerException] on failure, and nothing else.
/// A picture from an episode, and what it is called.
class EpisodeStill {
  const EpisodeStill(this.number, {this.title, this.image});

  final int number;
  final String? title;
  final RemoteFile? image;
}

/// [minutes] is how long most of them are.
typedef EpisodeStills = ({int? minutes, List<EpisodeStill> episodes});

abstract interface class Catalogue {
  /// The start of every shelf at once.
  Future<Map<Shelf, List<CatalogMedia>>> shelves(MediaType type);

  Future<CatalogPage> shelf(Shelf shelf, MediaType type, int page);

  /// Titles that match [query], if it is not empty, and [filters]. Those with
  /// a number in [without] are left out.
  Future<CatalogPage> search(
    String query,
    MediaType type,
    int page, {
    SearchFilters filters = const SearchFilters(),
    Iterable<int> without = const [],
  });

  /// Everything that can be in [SearchFilters.tags].
  Future<List<TagInfo>> tags();

  /// Titles by their numbers at MyAnimeList. Unknown ones are left out.
  Future<List<CatalogMedia>> byMalIds(MediaType type, List<int> ids);

  /// Titles by their own numbers here. Unknown ones are left out.
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids);

  /// The episodes that come out from [from] until [to], first one first. With
  /// [only], those of the titles with these numbers.
  Future<List<Airing>> airing(DateTime from, DateTime to, {List<int>? only});

  Future<CatalogDetails> details(int id);

  /// Every title of the story that the one with this number belongs to, in the
  /// order they came out. Only of the same type. Empty for one that stands
  /// alone.
  Future<List<SeriesPart>> series(int id);

  /// Pictures and names of its episodes, for as many as there are.
  Future<EpisodeStills> episodes(int id);

  /// The characters of a title, the main ones first.
  Future<CreditPage> characters(int id, int page);

  Future<PersonDetails> person(PersonKind kind, int id);
}
