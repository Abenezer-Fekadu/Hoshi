import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:http/http.dart' as http;
import 'package:lumen_player/lumen_player.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/providers.dart';
import '../../core/sources/episode_facts.dart';
import '../../core/sources/episode_notes.dart';
import '../../core/sources/open_unit.dart';
import '../../core/sources/source_providers.dart';
import '../../core/sources/video_choice.dart';
import '../../core/tracking/links.dart';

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
    this.beginWith = VideoQuality.best,
    this.audio = VideoAudio.sub,
    this.serverLabel,
    this.choice = _everyServer,
    this.onServers,
    this.parts = _noParts,
  });

  /// As the person set it, for the player and for a TV.
  factory EpisodePlaylist.forTitle(
    T Function<T>(ProviderListenable<T> provider) read,
    TitleKey key,
    MediaDetails details, {
    bool forTv = false,
  }) {
    final preferences = read(preferencesProvider);
    return EpisodePlaylist(
      titleKey: key,
      details: details,
      source: () => read(sourceProvider(key.sourceId).future),
      library: read(libraryRepositoryProvider),
      client: read(httpClientProvider),
      downloaded: (unitId) async {
        final kept = await read(downloadServiceProvider)
            .streams((sourceId: key.sourceId, unitId: unitId));
        // A TV gets one file from here, so not a video in pieces.
        final inPieces = kept?.first.file.url.path.endsWith('.m3u8') ?? false;
        return forTv && inPieces ? null : kept;
      },
      showSubtitles: preferences.get(Settings.subtitles),
      beginWith: qualityFor(preferences, key.sourceId),
      audio: audioFor(preferences, key.sourceId),
      serverLabel: preferences.get(Settings.server(key.sourceId)),
      choice: () => ServerChoice.of(read(preferencesProvider), key.sourceId),
      onServers: (servers) => learnServers(
        read(preferencesProvider.notifier),
        servers,
        extension: key.sourceId,
      ).ignore(),
      parts: (unit) async {
        final number = unit.number;
        if (!preferences.get(Settings.episodeFacts) ||
            number == null ||
            number != number.roundToDouble()) {
          return const [];
        }
        final link = await read(linkRepositoryProvider).watchLink(key).first;
        final mal = link?.ids.mal;
        return mal == null
            ? const []
            : read(episodeFactsProvider).parts(mal, number.round());
      },
    );
  }

  final TitleKey titleKey;
  final MediaDetails details;
  final Future<MediaSource> Function() source;
  final LibraryRepository library;
  final http.Client client;

  /// The episode as it is on this device, or null.
  final Future<List<VideoStream>?> Function(String unitId) downloaded;

  /// Whether to begin with subtitles, before the person has chosen.
  final bool showSubtitles;

  /// The quality to begin with, before the person has chosen.
  final VideoQuality beginWith;

  /// What to look for among the servers.
  final VideoAudio audio;

  /// What the person set about servers, which may change while playing.
  final ServerChoice Function() choice;
  final void Function(List<VideoServer> servers)? onServers;

  /// Where an episode has an opening and the like.
  final Future<List<EpisodePart>> Function(MediaUnit unit) parts;
  static Future<List<EpisodePart>> _noParts(MediaUnit _) async => const [];

  /// The ones of the episode that was prepared last.
  List<EpisodePart> partsNow = const [];

  static ServerChoice _everyServer() => const ServerChoice();

  /// Where the episode that was prepared last can be watched, and where it is
  /// watched now. Empty and null where there is no choice.
  List<VideoServer> servers = const [];
  VideoServer? server;

  /// Servers that did not work for this episode.
  final failed = <VideoServer>{};
  String? _unitId;

  /// The server the person has chosen, now or another time.
  String? serverLabel;

  /// The versions on offer at [server].
  List<VideoStream> streams = const [];

  /// Labels, so that a choice carries over to the next episode. Null until the
  /// person has chosen.
  String? quality;
  ({String? label})? subtitles;

  String get _id => '${titleKey.sourceId}/${titleKey.entryId}';

  late List<MediaItem> items = [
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

  /// Tells what the episodes are about and how far each was watched. Gives back
  /// how to change an item, for the player that has them already.
  MediaItem Function(MediaItem item) describe(
    EpisodeNotes notes,
    Map<String, UnitProgress> progress, {
    required String Function(DateTime date) day,
  }) {
    final cover = details.entry.cover;
    MediaItem described(MediaItem item) {
      final unit = unitOf(item);
      final note = notes.of(unit);
      final image =
          note.image ?? (cover?.url.isScheme('file') ?? true ? null : cover);
      return item.copyWith(
        title: episodeName(unit, note),
        poster: image == null ? null : '${image.url}',
        posterHeaders: image?.headers,
        description: note.description,
        duration: note.length,
        note: note.airedOn == null ? null : day(note.airedOn!),
        progress: switch (progress[unit.id]) {
          null => null,
          UnitProgress(completed: true) => 1,
          UnitProgress(:final position, :final total) =>
            total == 0 ? 0 : (position / total).clamp(0, 1).toDouble(),
        },
      );
    }

    items = [for (final item in items) described(item)];
    return described;
  }

  Future<MediaItem> prepare(MediaItem item) async {
    final unit = unitOf(item);
    partsNow = const [];
    // At the same time, so that nobody has to wait for it.
    final parts = this
        .parts(unit)
        .timeout(const Duration(seconds: 6), onTimeout: () => const [])
        .onError<Object>((_, _) => const []);
    await _findStreams(unit.id);
    partsNow = await parts;
    final stream = current!;
    final saved = (await library.watchProgress(titleKey).first)[unit.id];
    final shown = subtitles == null
        ? (showSubtitles ? stream.subtitles.firstOrNull?.label : null)
        : subtitles!.label;
    // What it is about may have become known meanwhile.
    final known = items.firstWhere((other) => other.ref == item.ref);
    return known.copyWith(
      src: '${stream.file.url}',
      headers: stream.file.headers,
      startTime: Duration(seconds: saved == null ? 0 : resumePosition(saved)),
      // Null lets Lumen look at the names of chapters.
      markers: partsNow.isEmpty
          ? null
          : [
              for (final part in partsNow)
                SkipMarker(
                  switch (part.kind) {
                    PartKind.opening => MarkerKind.intro,
                    PartKind.ending => MarkerKind.credits,
                    PartKind.recap => MarkerKind.recap,
                  },
                  part.start,
                  part.end,
                ),
            ],
      textTracks: await Future.wait([
        for (final track in stream.subtitles)
          _textTrack(track, isDefault: track.label == shown),
      ]),
    );
  }

  Future<void> _findStreams(String unitId) async {
    // Once nothing worked, trying again means trying everything again.
    if (_unitId != unitId || failed.length >= servers.length) failed.clear();
    _unitId = unitId;
    server = null;
    streams = const [];
    if (await downloaded(unitId) case final kept?) {
      servers = const [];
      streams = kept;
      return;
    }
    final from = await source();
    // Kept while trying one after the other: asking again costs time.
    if (failed.isEmpty) {
      final all = await from.servers(unitId);
      onServers?.call(all);
      servers = choice().allowed(all);
    }
    if (servers.isEmpty) {
      streams = await from.streams(unitId);
      if (streams.isEmpty) throw _noVideo;
      return;
    }
    var problem = _noVideo;
    for (final candidate in inOrderOfChoice(
      servers,
      chosen: serverLabel,
      audio: audio,
      choice: choice(),
    )) {
      if (failed.contains(candidate)) continue;
      try {
        streams = await from.streams(unitId, server: candidate.id);
        if (streams.isNotEmpty) {
          server = candidate;
          return;
        }
      } on SourceException catch (error) {
        problem = error;
      }
      failed.add(candidate);
    }
    throw problem;
  }

  static const _noVideo = SourceException('This episode has no video.');

  /// The one to go to for [kind], if possible at the same place.
  VideoServer serverWith(VideoAudio kind) {
    final fitting = servers.where((s) => s.audio == kind);
    return fitting.where((s) => s.name == server?.name).firstOrNull ??
        fitting.first;
  }

  /// Watches from [chosen] from now on, also when it did not work before.
  void chooseServer(VideoServer chosen) {
    serverLabel = chosen.label;
    failed.remove(chosen);
  }

  /// Notes that the video of [server] does not play. Whether there is another
  /// server left to try.
  bool giveUpOnServer() {
    final current = server;
    if (current == null) return false;
    failed.add(current);
    server = null;
    return failed.length < servers.length;
  }

  /// The chosen quality, or else the one to begin with.
  VideoStream? get current =>
      streams.where((stream) => stream.label == quality).firstOrNull ??
      chooseStream(streams, beginWith);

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
