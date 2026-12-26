import 'package:source_api/source_api.dart' show RemoteFile;

import 'media.dart';

/// What can be a favourite.
enum FavouriteKind { anime, manga, character, staff }

/// Something a person likes best of all, as the service shows it to everybody.
class Favourite {
  const Favourite({
    required this.kind,
    required this.id,
    required this.name,
    this.picture,
    this.media,
  });

  final FavouriteKind kind;
  final int id;
  final String name;
  final RemoteFile? picture;

  /// For anime and manga, with their other names.
  final CatalogMedia? media;
}

/// A service that keeps favourites. MyAnimeList has them on its site, but does
/// not let apps see or change them.
abstract interface class FavouriteKeeper {
  /// Every favourite, in the person's order within each kind.
  Future<List<Favourite>> favourites(String token);

  /// Makes something a favourite, or no longer one. Does nothing when that is
  /// how it is already.
  Future<void> setFavourite(
    String token,
    FavouriteKind kind,
    int id, {
    required bool isFavourite,
  });
}
