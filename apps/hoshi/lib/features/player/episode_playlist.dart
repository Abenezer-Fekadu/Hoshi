import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:lumen_player/lumen_player.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/library_repository.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';

/// Turns the episodes of a title into a playlist for Lumen.
///
/// The playlist only names the episodes. Lumen calls [prepare] just before it
/// plays one, and that is when the extension is asked for the video, because
/// such links often stop working after a while.
class EpisodePlaylist {
  EpisodePlaylist({
    required this.titleKey,
    required this.details,
    required this.source,
    required this.library,
    required this.client,
    required this.downloaded,
    this.showSubtitles = true,
    this.preferSmall = false,
  });

  final TitleKey titleKey;
  final MediaDetails details;
  final Future<MediaSource> Function() source;
  final LibraryRepository library;
  final http.Client client;

  /// The episode as it is on this device, or null.
  final Future<List<VideoStream>?> Function(String unitId) downloaded;

  /// Whether to begin with subtitles, before the person has chosen.
  final bool showSubtitles;

  /// Begin with the smallest version instead of the first one.
  final bool preferSmall;

  /// The versions on offer for the episode that was prepared last.
  List<VideoStream> streams = const [];

  /// Labels, so that a choice carries over to the next episode. Null until the
  /// person has chosen.
  String? quality;
  ({String? label})? subtitles;

  String get _id => '${titleKey.sourceId}/${titleKey.entryId}';

  late final List<MediaItem> items = [
    for (final unit in details.units)
      MediaItem(
        '',
        id: '$_id/${unit.id}',
        ref: unit.id,
        // Marked intros are shared by every episode of a series.
        series: _id,
        title: unit.title,
        subtitle: details.entry.title,
      ),
  ];

  MediaUnit unitOf(MediaItem item) =>
      details.units.firstWhere((unit) => unit.id == item.ref);

  Future<MediaItem> prepare(MediaItem item) async {
    final unit = unitOf(item);
    streams =
        await downloaded(unit.id) ?? await (await source()).streams(unit.id);
    if (streams.isEmpty) {
      throw const SourceException('This episode has no video.');
    }
    final stream = current!;
    final saved = (await library.watchProgress(titleKey).first)[unit.id];
    final shown = subtitles == null
        ? (showSubtitles ? stream.subtitles.firstOrNull?.label : null)
        : subtitles!.label;
    return MediaItem(
      '${stream.file.url}',
      headers: stream.file.headers,
      startTime: Duration(seconds: saved == null ? 0 : resumePosition(saved)),
      id: item.id,
      ref: item.ref,
      series: item.series,
      title: item.title,
      subtitle: item.subtitle,
      textTracks: await Future.wait([
        for (final track in stream.subtitles)
          _textTrack(track, isDefault: track.label == shown),
      ]),
    );
  }

  /// The chosen quality, or else the smallest or the first one.
  VideoStream? get current =>
      streams.where((stream) => stream.label == quality).firstOrNull ??
      (preferSmall ? _smallest : null) ??
      streams.firstOrNull;

  VideoStream? get _smallest => streams
      .where((stream) => stream.height != null)
      .fold(null, (a, b) => a == null || b.height! < a.height! ? b : a);

  /// Lumen fetches subtitles itself, but without headers. Where a site wants
  /// those, the file is downloaded here.
  Future<TextTrack> _textTrack(
    SubtitleTrack track, {
    required bool isDefault,
  }) async {
    String? content;
    if (track.file.url.isScheme('file')) {
      content = utf8.decode(
        await File.fromUri(track.file.url).readAsBytes(),
        allowMalformed: true,
      );
    } else if (track.file.headers.isNotEmpty) {
      try {
        final response = await client.get(
          track.file.url,
          headers: track.file.headers,
        );
        if (response.statusCode == 200) {
          content = utf8.decode(response.bodyBytes, allowMalformed: true);
        }
      } on http.ClientException {
        // The video is worth watching without it.
      }
    }
    return TextTrack(
      label: track.label,
      language: track.language,
      src: '${track.file.url}',
      content: content,
      isDefault: isDefault,
    );
  }
}

/// Where Lumen keeps marked intros and subtitles found online. Watching
/// progress is Hoshi's own, in the library.
class PlayerStorage implements LumenStorage {
  const PlayerStorage(this._db);

  final AppDatabase _db;

  @override
  Future<String?> get(String key) async => (await (_db.select(
    _db.preferences,
  )..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  @override
  Future<void> set(String key, String value) => _db
      .into(_db.preferences)
      .insertOnConflictUpdate(
        PreferencesCompanion.insert(key: key, value: value),
      );

  @override
  Future<void> remove(String key) =>
      (_db.delete(_db.preferences)..where((t) => t.key.equals(key))).go();
}
