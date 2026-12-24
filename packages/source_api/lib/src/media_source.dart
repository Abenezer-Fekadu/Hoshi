import 'exceptions.dart';
import 'manifest.dart';
import 'media.dart';

enum SourceListing { popular, latest }

/// Anything the app can browse. Every method throws [SourceException] on
/// failure, and nothing else.
abstract interface class MediaSource {
  SourceManifest get manifest;

  Future<MediaPage> browse(SourceListing listing, MediaType type, int page);

  Future<MediaPage> search(String query, MediaType type, int page);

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
