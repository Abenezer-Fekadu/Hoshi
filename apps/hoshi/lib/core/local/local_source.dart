import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:source_api/source_api.dart';

import 'file_index.dart';
import 'folders.dart';
import 'local_library.dart';
import 'unpacker.dart';

/// Not a name that an extension can have.
const localSourceId = '@files';

const localManifest = SourceManifest(
  id: localSourceId,
  name: 'Local source',
  version: 1,
  apiVersion: sourceApiVersion,
  language: 'all',
  types: {MediaType.anime, MediaType.manga},
  hosts: [],
  icon: '📁',
  raw: {},
);

MediaEntry localEntry(LocalLibrary library, LocalTitle title) => MediaEntry(
  id: title.id,
  type: title.type,
  title: title.name,
  cover: library.coverOf(title),
);

/// The person's own files, for every screen that shows an extension.
class LocalSource implements MediaSource {
  const LocalSource(this._library, this._unpacker, this._passing);

  static const _pageSize = 60;

  final LocalLibrary Function() _library;
  final Unpacker _unpacker;

  /// Where subtitles are put for the player, which cannot open every folder.
  final Future<Directory> Function() _passing;

  @override
  SourceManifest get manifest => localManifest;

  @override
  Future<MediaPage> browse(
    SourceListing listing,
    MediaType type,
    int page,
  ) async {
    final titles = _library().of(type).toList();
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
      for (final manga in _library().of(type))
        if (_simple(manga.name) case final name
            when words.every(name.contains) ||
                (name.isNotEmpty && _simple(query).contains(name)))
          manga,
    ], page);
  }

  MediaPage _page(List<LocalTitle> titles, int page) {
    final from = (page - 1) * _pageSize;
    return MediaPage(
      entries: [
        for (final manga in titles.skip(from).take(_pageSize)) _entry(manga),
      ],
      hasNextPage: titles.length > from + _pageSize,
    );
  }

  MediaEntry _entry(LocalTitle manga) => localEntry(_library(), manga);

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
  Future<List<RemoteFile>> pages(String unitId) =>
      _unpacker.pages(_unit(unitId));

  LocalUnit _unit(String id) {
    for (final title in _library().titles) {
      for (final unit in title.units) {
        if (unit.id == id) return unit;
      }
    }
    throw const SourceException('This file is not in your folder any more.');
  }

  @override
  Future<List<VideoServer>> servers(String unitId) async => const [];

  @override
  Future<List<VideoStream>> streams(String unitId, {String? server}) async {
    final [video, ...others] = _unit(unitId).files;
    final subtitles = <SubtitleTrack>[];
    for (final file in others) {
      try {
        subtitles.add(await _subtitles(video, file));
      } on Object catch (error) {
        // The episode is worth watching without them.
        debugPrint('Subtitles could not be read: $error');
      }
    }
    return [
      VideoStream(
        file: RemoteFile(_addressOf(video)),
        label: 'File',
        subtitles: subtitles,
      ),
    ];
  }

  static Uri _addressOf(FoundFile file) => file.ref.startsWith('content:')
      ? Uri.parse(file.ref)
      : Uri.file(file.ref);

  Future<SubtitleTrack> _subtitles(FoundFile video, FoundFile file) async {
    // "Episode 1.en.srt" next to "Episode 1.mkv".
    final code = RegExp(r'\.([A-Za-z]{2,3}(?:-[A-Za-z]+)?)\.[A-Za-z]+$')
        .firstMatch(file.path)?[1];
    final track = (code: code, name: file.path.split('/').last);
    var address = _addressOf(file);
    if (!address.isScheme('file')) {
      final folder = Directory('${(await _passing()).path}/subtitles');
      await folder.create(recursive: true);
      final copy = File(
        '${folder.path}/${sha1.convert(utf8.encode('${file.ref} ${file.modified}'))}'
        '.${track.name.split('.').last}',
      );
      if (!await copy.exists()) {
        final source = await openFound(file);
        try {
          await copy.writeAsBytes(await source.read(0, source.length));
        } finally {
          await source.close();
        }
      }
      address = copy.uri;
    }
    return SubtitleTrack(
      file: RemoteFile(address),
      label: code == null ? 'Subtitles' : 'Subtitles ($code)',
      language: code,
    );
  }

  @override
  void dispose() {}
}

String _simple(String text) => text
    .toLowerCase()
    .replaceAll(RegExp("['’`]"), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
