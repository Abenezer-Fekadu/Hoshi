import 'package:source_api/source_api.dart' show MediaType;

import 'exceptions.dart';
import 'media.dart';

/// Ready-made lists to look around in.
enum Shelf {
  trending,

  /// Anime of the current season. For manga, whatever is being published.
  current,
  upcoming,
  popular,
  best;

  String label(MediaType type) => switch (this) {
    trending => 'Trending now',
    current => type == MediaType.anime ? 'This season' : 'Being published',
    upcoming => 'Coming up',
    popular => 'All-time favourites',
    best => 'Highest rated',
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

/// A place to find anime and manga. Works without signing in. Every method
/// throws [TrackerException] on failure, and nothing else.
abstract interface class Catalogue {
  /// The start of every shelf at once.
  Future<Map<Shelf, List<CatalogMedia>>> shelves(MediaType type);

  Future<CatalogPage> shelf(Shelf shelf, MediaType type, int page);

  Future<CatalogPage> search(String query, MediaType type, int page);

  /// Titles by their numbers at MyAnimeList. Unknown ones are left out.
  Future<List<CatalogMedia>> byMalIds(MediaType type, List<int> ids);

  /// Titles by their own numbers here. Unknown ones are left out.
  Future<List<CatalogMedia>> byIds(MediaType type, List<int> ids);

  Future<CatalogDetails> details(int id);

  /// The characters of a title, the main ones first.
  Future<CreditPage> characters(int id, int page);

  Future<PersonDetails> person(PersonKind kind, int id);
}
