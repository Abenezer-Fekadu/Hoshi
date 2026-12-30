import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:lumen_player/lumen_player.dart' show MediaItem;
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart';

import '../../core/cast/tv.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/providers.dart';
import '../../core/sources/source_providers.dart';
import '../player/episode_playlist.dart';

/// The television that is linked, and what it plays.
@immutable
class CastState {
  const CastState({
    this.tv,
    this.status = TvStatus.connected,
    this.key,
    this.details,
    this.index = 0,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume,
    this.problem,
    this.lost,
  });

  /// Null while episodes play on this device.
  final Tv? tv;
  final TvStatus status;
  final TitleKey? key;
  final MediaDetails? details;
  final int index;
  final Duration position;
  final Duration duration;
  final double? volume;

  /// Why the episode does not play.
  final String? problem;

  /// The television whose connection broke. Nothing should begin to play here
  /// just because of that.
  final Tv? lost;

  MediaUnit? get unit => details?.units.elementAtOrNull(index);
  bool get isPlaying => status == TvStatus.playing;
  bool get isBusy => status == TvStatus.loading;
  bool get hasNext => details != null && index < details!.units.length - 1;

  CastState _with({
    TvStatus? status,
    Duration? position,
    Duration? duration,
    double? volume,
    String? problem,
  }) => CastState(
    tv: tv,
    status: status ?? this.status,
    key: key,
    details: details,
    index: index,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    volume: volume ?? this.volume,
    problem: problem,
  );
}

final castProvider = NotifierProvider<CastController, CastState>(
  CastController.new,
);

/// Where subtitles that need headers wait for the television.
final castFolderProvider = Provider<Future<Directory> Function()>(
  (ref) =>
      () async => Directory('${(await getTemporaryDirectory()).path}/cast'),
);

/// Plays episodes on a television and keeps the progress, as the player does
/// on this device.
class CastController extends Notifier<CastState> {
  static const _saveEvery = Duration(seconds: 5);

  TvSession? _session;
  final _listening = <StreamSubscription<void>>[];
  EpisodePlaylist? _playlist;
  Duration _savedAt = Duration.zero;

  /// Goes up with every episode, so that an old one that comes late is not
  /// played over it.
  var _turn = 0;

  /// Whether the current episode has played. Before that, a television says
  /// that it is idle.
  var _began = false;
  ({TitleKey key, int index})? _last;

  /// The end of what the television was asked to open last. It ignores
  /// others until then.
  Future<void> _opening = Future.value();

  EpisodePlaylist? get playlist => _playlist;

  /// What to begin with once a television is linked, set by the player.
  ({TitleKey key, int index, Duration? from})? pending;

  @override
  CastState build() {
    ref.onDispose(() => _close().ignore());
    return const CastState();
  }

  /// Where the television was when it was let go, once.
  ({TitleKey key, int index})? takeLast() {
    final last = _last;
    _last = null;
    return last;
  }

  /// Throws when it does not answer.
  Future<void> link(Tv tv) async {
    if (state.tv == tv) return;
    await unlink();
    final session = await ref.read(tvFinderProvider).connect(tv);
    _session = session;
    _listening.addAll([
      session.status.listen(_onStatus),
      session.position.listen(_onPosition),
      session.duration.listen((duration) {
        if (state.unit != null) state = state._with(duration: duration);
      }),
      session.volume.listen((volume) => state = state._with(volume: volume)),
    ]);
    state = CastState(tv: tv);
  }

  /// Goes back to this device.
  Future<void> unlink({bool lost = false}) async {
    if (_session == null) return;
    _save();
    if (state.key case final key?) _last = (key: key, index: state.index);
    state = CastState(lost: lost ? state.tv : null);
    await _close();
  }

  /// The person knows that the connection broke.
  void acceptLoss() {
    if (state.lost != null) state = const CastState();
  }

  Future<void> _close() async {
    _turn++;
    final session = _session;
    _session = null;
    _playlist = null;
    for (final subscription in _listening) {
      subscription.cancel().ignore();
    }
    _listening.clear();
    try {
      await session?.close();
    } on Object catch (error) {
      debugPrint('The TV was not told goodbye: $error');
    }
    await CastKeeper.release();
  }

  /// Plays an episode [from] a place or, without one, where it was left.
  Future<void> play(
    TitleKey key,
    MediaDetails details,
    int index, {
    Duration? from,
  }) async {
    if (_session == null) return;
    _save();
    if (_playlist == null || state.key != key) {
      _playlist = EpisodePlaylist.forTitle(ref.read, key, details, forTv: true);
    }
    state = CastState(
      tv: state.tv,
      status: TvStatus.loading,
      key: key,
      details: details,
      index: index,
      volume: state.volume,
    );
    await _open(from);
  }

  Future<void> _open(Duration? from) async {
    final turn = ++_turn;
    final playlist = _playlist!, session = _session!;
    final CastState(:tv, :details, :unit) = state;
    _began = false;
    CastKeeper.keep(
      tv!.name,
      '${details!.entry.title}, ${unit!.title}',
    ).ignore();
    while (true) {
      try {
        final item = await playlist.prepare(playlist.items[state.index]);
        if (turn != _turn) return;
        final video = await _videoOf(item, from ?? item.startTime);
        if (turn != _turn) return;
        await _opening;
        if (turn != _turn) return;
        final opening = session.open(video);
        _opening = opening.then((_) {}, onError: (_) {});
        await opening;
        if (turn == _turn) _began = true;
        return;
      } on SourceException catch (error) {
        if (turn == _turn) _fail(error.message);
        return;
      } on Object catch (error) {
        debugPrint('The TV does not play it: ${error.runtimeType}');
        if (turn != _turn) return;
        // Another server may have it in a way that this TV understands.
        if (playlist.giveUpOnServer()) continue;
        _fail('${tv.name} cannot play this episode.');
        return;
      }
    }
  }

  void _fail(String problem) =>
      state = state._with(status: TvStatus.stopped, problem: problem);

  Future<TvVideo> _videoOf(MediaItem item, Duration? from) async {
    final url = Uri.parse(item.src);
    if (url.isScheme('content')) {
      throw const SourceException(
        'A TV cannot get videos out of your own folders on this phone.',
      );
    }
    final CastState(:details, :unit) = state;
    final subtitles = <TvSubtitle>[];
    TvSubtitle? first;
    for (final (index, track) in item.textTracks.indexed) {
      var address = Uri.tryParse(track.src ?? '');
      if (track.content case final content?) {
        final folder = await ref.read(castFolderProvider)();
        await folder.create(recursive: true);
        final srt = !content.trimLeft().startsWith('WEBVTT');
        final file = File('${folder.path}/$index.${srt ? 'srt' : 'vtt'}');
        await file.writeAsString(content);
        address = file.uri;
      }
      if (address == null || !address.hasScheme) continue;
      final subtitle = (
        url: address,
        label: track.label,
        language: track.language ?? 'und',
      );
      subtitles.add(subtitle);
      if (track.isDefault) first = subtitle;
    }
    final cover = details!.entry.cover?.url;
    return TvVideo(
      url: url,
      kind: await kindOf(ref.read(httpClientProvider), url, item.headers),
      headers: item.headers,
      title: '${details.entry.title}, ${unit!.title}',
      picture: cover != null && cover.scheme.startsWith('http') ? cover : null,
      from: from ?? Duration.zero,
      subtitles: subtitles,
      subtitle: first,
    );
  }

  void _onStatus(TvStatus status) {
    if (status == TvStatus.gone) {
      unawaited(unlink(lost: true));
      return;
    }
    if (state.unit == null) return;
    if (status == TvStatus.stopped) {
      // While an episode is being opened, this is about the one before.
      if (!_began) return;
      final CastState(:position, :duration) = state;
      final ended =
          duration > Duration.zero &&
          position >= duration - const Duration(seconds: 15);
      _save(finished: ended);
      if (ended &&
          state.hasNext &&
          ref.read(preferencesProvider).get(Settings.autoplayNext)) {
        unawaited(next());
        return;
      }
    }
    if (status == TvStatus.paused) _save();
    state = state._with(status: status, problem: state.problem);
  }

  void _onPosition(Duration position) {
    if (!_began || state.unit == null) return;
    state = state._with(position: position, problem: state.problem);
    if ((position - _savedAt).abs() >= _saveEvery) _save();
  }

  void _save({bool finished = false}) {
    final CastState(:key, :details, :unit, :position, :duration) = state;
    if (key == null || unit == null || !_began) return;
    if (position == Duration.zero || duration == Duration.zero) return;
    _savedAt = position;
    final watchedAt = ref.read(preferencesProvider).get(Settings.watchedAt);
    ref
        .read(libraryRepositoryProvider)
        .saveProgress(
          key: key,
          entry: details!.entry,
          unit: unit,
          position: position.inSeconds,
          total: duration.inSeconds,
          completed: finished || position >= duration * watchedAt,
        )
        .ignore();
  }

  Future<void> next() => _step(1);
  Future<void> previous() => _step(-1);

  Future<void> _step(int by) async {
    final CastState(:key, :details, :index) = state;
    if (key == null || index + by < 0 || index + by >= details!.units.length) {
      return;
    }
    await play(key, details, index + by);
  }

  Future<void> toggle() async {
    if (state.status == TvStatus.stopped) return again();
    await _tell(
      (session) => state.isPlaying ? session.pause() : session.play(),
    );
  }

  /// Opens the episode once more where it was, after another server was chosen
  /// or it did not work.
  Future<void> again() async {
    if (state.unit == null) return;
    final position = state.position;
    _save();
    state = state._with(status: TvStatus.loading);
    await _open(position > Duration.zero ? position : null);
  }

  Future<void> seek(Duration position) async {
    final to = position < Duration.zero
        ? Duration.zero
        : position > state.duration
        ? state.duration
        : position;
    state = state._with(position: to);
    await _tell((session) => session.seek(to));
  }

  Future<void> setVolume(double volume) async {
    state = state._with(volume: volume, problem: state.problem);
    await _tell((session) => session.setVolume(volume));
  }

  Future<void> _tell(Future<void> Function(TvSession session) order) async {
    final session = _session;
    if (session == null) return;
    try {
      await order(session);
    } on Object catch (error) {
      debugPrint('The TV did not do it: $error');
      if (ref.mounted && _session == session) {
        state = state._with(problem: '${state.tv!.name} did not answer.');
      }
    }
  }
}

/// What kind of video [url] is. Televisions want to know before they open it.
Future<VideoKind> kindOf(
  http.Client client,
  Uri url,
  Map<String, String> headers,
) async {
  final path = url.path.toLowerCase();
  for (final (ending, kind) in const [
    ('.m3u8', VideoKind.hls),
    ('.mp4', VideoKind.mp4),
    ('.m4v', VideoKind.mp4),
    ('.webm', VideoKind.mp4),
    ('.mkv', VideoKind.mkv),
    ('.ts', VideoKind.ts),
  ]) {
    if (path.endsWith(ending)) return kind;
  }
  if (!url.scheme.startsWith('http')) return VideoKind.mp4;
  // The address does not say, so look at how it begins.
  try {
    final response = await client
        .send(
          http.Request('GET', url)
            ..headers.addAll({...headers, 'Range': 'bytes=0-63'}),
        )
        .timeout(const Duration(seconds: 10));
    final type = response.headers['content-type'] ?? '';
    final start = await response.stream.first;
    if (type.contains('mpegurl') ||
        String.fromCharCodes(start.take(7)) == '#EXTM3U') {
      return VideoKind.hls;
    }
    if (type.contains('matroska')) return VideoKind.mkv;
    if (type.contains('mp2t')) return VideoKind.ts;
  } on Object {
    // Then it is what most are.
  }
  return VideoKind.mp4;
}
