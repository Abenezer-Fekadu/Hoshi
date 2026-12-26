import 'exceptions.dart';
import 'filters.dart';
import 'manifest.dart';
import 'media.dart';

enum SourceListing { popular, latest }

/// What is needed to open a title.
typedef TitleAddress = ({String id, MediaType type});

/// Anything the app can browse. Every method throws [SourceException] on
/// failure, and nothing else.
abstract interface class MediaSource {
  SourceManifest get manifest;

  Future<MediaPage> browse(SourceListing listing, MediaType type, int page);

  /// [filters] are choices among those of [filters]. With some, the [query] may
  /// be empty.
  Future<MediaPage> search(
    String query,
    MediaType type,
    int page, {
    FilterChoices filters = const FilterChoices.none(),
  });

  /// How titles can be narrowed down. Empty when they cannot.
  Future<List<SourceFilter>> filters(MediaType type);

  /// The title that an address of the site is about. Null when it is about
  /// something else, or when the source cannot tell.
  Future<TitleAddress?> locate(Uri link);

  Future<MediaDetails> details(String entryId, MediaType type);

  /// The images of one manga chapter, in order.
  Future<List<RemoteFile>> pages(String unitId);

  /// Where one anime episode can be watched, best first. Empty when there is
  /// only one place, and then [streams] is all there is to ask.
  Future<List<VideoServer>> servers(String unitId);

  /// The playable versions of one anime episode, best first. [server] is the
  /// id of one of [servers]; without it, the extension decides.
  Future<List<VideoStream>> streams(String unitId, {String? server});

  void dispose();
}
