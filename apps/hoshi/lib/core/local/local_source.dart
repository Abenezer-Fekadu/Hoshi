import 'package:source_api/source_api.dart';

import 'file_index.dart';
import 'local_library.dart';
import 'unpacker.dart';

/// Not a name that an extension can have.
const localSourceId = '@files';

const localManifest = SourceManifest(
  id: localSourceId,
  name: 'Files on this device',
  version: 1,
  apiVersion: sourceApiVersion,
  language: 'all',
  types: {MediaType.manga},
  hosts: [],
  icon: '📁',
  raw: {},
);

MediaEntry localEntry(LocalLibrary library, LocalManga manga) => MediaEntry(
  id: manga.name,
  type: MediaType.manga,
  title: manga.name,
  cover: library.coverOf(manga),
);

/// The person's own files, for every screen that shows an extension.
class LocalSource implements MediaSource {
  const LocalSource(this._library, this._unpacker);

  static const _pageSize = 60;

  final LocalLibrary Function() _library;
  final Unpacker _unpacker;

  @override
  SourceManifest get manifest => localManifest;

  @override
  Future<MediaPage> browse(
    SourceListing listing,
    MediaType type,
    int page,
  ) async {
    final titles = [..._library().titles];
    if (listing == SourceListing.latest) {
      titles.sort((a, b) => b.modified.compareTo(a.modified));
    }
    return _page(titles, page);
  }

  @override
  Future<List<SourceFilter>> filters(MediaType type) async => const [];

  @override
  Future<TitleAddress?> locate(Uri link) async => null;

  @override
  Future<MediaPage> search(
    String query,
    MediaType type,
    int page, {
    FilterChoices filters = const FilterChoices.none(),
  }) async {
    final words = _simple(query).split(' ');
    // Longer names of the same title should still find it.
    return _page([
      for (final manga in _library().titles)
        if (_simple(manga.name) case final name
            when words.every(name.contains) ||
                (name.isNotEmpty && _simple(query).contains(name)))
          manga,
    ], page);
  }

  MediaPage _page(List<LocalManga> titles, int page) {
    final from = (page - 1) * _pageSize;
    return MediaPage(
      entries: [
        for (final manga in titles.skip(from).take(_pageSize)) _entry(manga),
      ],
      hasNextPage: titles.length > from + _pageSize,
    );
  }

  MediaEntry _entry(LocalManga manga) => localEntry(_library(), manga);

  @override
  Future<MediaDetails> details(String entryId, MediaType type) async {
    final manga = _library().find(entryId);
    if (manga == null) {
      throw const SourceException(
        'This is not in your folder any more. Scan it again if you moved it.',
      );
    }
    return MediaDetails(
      entry: _entry(manga),
      units: [
        for (final unit in manga.units)
          MediaUnit(
            id: unit.id,
            title: unit.title,
            number: unit.number,
            volume: unit.volume,
            publishedAt: unit.modified.millisecondsSinceEpoch == 0
                ? null
                : unit.modified,
          ),
      ],
    );
  }

  @override
  Future<List<RemoteFile>> pages(String unitId) {
    for (final manga in _library().titles) {
      for (final unit in manga.units) {
        if (unit.id == unitId) return _unpacker.pages(unit);
      }
    }
    throw const SourceException('This file is not in your folder any more.');
  }

  @override
  Future<List<VideoServer>> servers(String unitId) async => const [];

  @override
  Future<List<VideoStream>> streams(String unitId, {String? server}) async =>
      const [];

  @override
  void dispose() {}
}

String _simple(String text) => text
    .toLowerCase()
    .replaceAll(RegExp("['’`]"), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
