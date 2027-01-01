import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart'
    hide VideoTrack;
import 'package:video_player_platform_interface/video_player_platform_interface.dart'
    as platform
    show VideoTrack;

/// Lumen plays through `video_player`, which has no engine for Linux and
/// Windows. This supplies one, on mpv. Phones and Macs use their own.
class DesktopEngine extends VideoPlayerPlatform {
  static bool get isNeeded => Platform.isLinux || Platform.isWindows;

  static void registerIfNeeded() {
    if (!isNeeded) return;
    MediaKit.ensureInitialized();
    VideoPlayerPlatform.instance = DesktopEngine();
  }

  /// What the person wants of the next video. Set before it opens.
  static var usesHardware = true;
  static var bufferMegabytes = 32;

  final _sessions = <int, _Session>{};
  var _lastId = 0;

  Player? _player(int id) => _sessions[id]?.player;

  @override
  Future<void> init() async {
    // Also called after a hot restart, when old videos may still be playing.
    await Future.wait(_sessions.keys.toList().map(dispose));
  }

  @override
  Future<int?> create(DataSource dataSource) async {
    final id = ++_lastId;
    _sessions[id] = _Session(
      Media(
        dataSource.sourceType == DataSourceType.asset
            ? 'asset:///${dataSource.asset}'
            : dataSource.uri!,
        httpHeaders: dataSource.httpHeaders,
      ),
    );
    return id;
  }

  @override
  Future<void> dispose(int playerId) async =>
      _sessions.remove(playerId)?.dispose();

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      _sessions[playerId]!.events.stream;

  @override
  Widget buildView(int playerId) => Video(
    key: ValueKey(playerId),
    controller: _sessions[playerId]!.video,
    controls: null,
    // Frames may be see-through, and Lumen draws a glow behind the picture.
    fill: const Color(0xFF000000),
    pauseUponEnteringBackgroundMode: false,
  );

  @override
  Future<void> play(int playerId) async => _player(playerId)?.play();

  @override
  Future<void> pause(int playerId) async => _player(playerId)?.pause();

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      _player(playerId)?.seek(position);

  @override
  Future<Duration> getPosition(int playerId) async =>
      _player(playerId)?.state.position ?? Duration.zero;

  @override
  Future<void> setVolume(int playerId, double volume) async =>
      _player(playerId)?.setVolume(volume * 100);

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async =>
      _player(playerId)?.setRate(speed);

  @override
  Future<void> setLooping(int playerId, bool looping) async =>
      _player(playerId)
          ?.setPlaylistMode(looping ? PlaylistMode.single : PlaylistMode.none);

  @override
  bool isAudioTrackSupportAvailable() => true;

  @override
  Future<List<VideoAudioTrack>> getAudioTracks(int playerId) async {
    final player = _player(playerId);
    if (player == null) return const [];
    // Next to the real ones, mpv lists "auto" and "no".
    final tracks = [
      for (final track in player.state.tracks.audio)
        if (int.tryParse(track.id) != null) track,
    ];
    final chosen = player.state.track.audio.id;
    // A stream in several versions has the same sounds with each of them.
    final heard = <Object>{};
    if (_versions(player).length > 1) {
      tracks.retainWhere(
        (t) => t.id == chosen || heard.add((t.title, t.language)),
      );
    }
    final now =
        tracks.where((t) => t.id == chosen).firstOrNull ??
        tracks.where((t) => t.isDefault ?? false).firstOrNull ??
        tracks.firstOrNull;
    return [
      for (final track in tracks)
        VideoAudioTrack(
          id: track.id,
          label: track.title,
          language: track.language,
          isSelected: track == now,
          channelCount: track.audiochannels ?? track.channelscount,
          codec: track.codec,
        ),
    ];
  }

  @override
  Future<void> selectAudioTrack(int playerId, String trackId) async {
    final player = _player(playerId);
    final track = player?.state.tracks.audio
        .where((t) => t.id == trackId)
        .firstOrNull;
    if (track != null) await player!.setAudioTrack(track);
  }

  static List<VideoTrack> _versions(Player player) => [
    for (final track in player.state.tracks.video)
      if (int.tryParse(track.id) != null && (track.h ?? 0) > 0) track,
  ];

  @override
  bool isVideoTrackSupportAvailable() => true;

  @override
  Future<List<platform.VideoTrack>> getVideoTracks(int playerId) async {
    final player = _player(playerId);
    if (player == null) return const [];
    final chosen = player.state.track.video.id;
    return [
      for (final track in _versions(player))
        platform.VideoTrack(
          id: track.id,
          isSelected: track.id == chosen,
          label: track.title,
          bitrate: track.bitrate,
          width: track.w,
          height: track.h,
          codec: track.codec,
        ),
    ];
  }

  @override
  Future<void> selectVideoTrack(
    int playerId,
    platform.VideoTrack? track,
  ) async {
    final player = _player(playerId);
    if (player == null) return;
    final chosen = _versions(player)
        .where((other) => other.id == track?.id)
        .firstOrNull;
    await player.setVideoTrack(chosen ?? VideoTrack.auto());
  }

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

/// One open video, and its news in the form `video_player` expects.
class _Session {
  _Session(Media media) {
    video = VideoController(
      player,
      configuration: VideoControllerConfiguration(
        hwdec: DesktopEngine.usesHardware ? null : 'no',
      ),
    );
    // It waits for the next frame without asking for one, so in a window where
    // nothing moves it would wait forever.
    WidgetsBinding.instance.scheduleFrame();
    final stream = player.stream;
    _subscriptions = [
      stream.duration.listen((_) => _checkReady()),
      stream.videoParams.listen((_) => _checkReady()),
      stream.playing.listen(
        (playing) => _send(
          VideoEvent(
            eventType: VideoEventType.isPlayingStateUpdate,
            isPlaying: playing,
          ),
        ),
      ),
      stream.buffering.listen(
        (buffering) => _send(
          VideoEvent(
            eventType: buffering
                ? VideoEventType.bufferingStart
                : VideoEventType.bufferingEnd,
          ),
        ),
      ),
      stream.buffer.listen(
        (until) => _send(
          VideoEvent(
            eventType: VideoEventType.bufferingUpdate,
            buffered: [DurationRange(Duration.zero, until)],
          ),
        ),
      ),
      stream.completed.where((completed) => completed).listen((_) {
        _send(VideoEvent(eventType: VideoEventType.completed));
      }),
      stream.error.listen((message) {
        debugPrint('Player: $message');
        _lastProblem = message;
        // Most messages are warnings, such as one decoder being swapped for
        // another, so only a video that never opens counts as a failure.
        if (message.startsWith('Failed to open')) _fail(message);
      }),
    ];
    _timeout = Timer(
      _openTimeout,
      () => _fail(_lastProblem ?? 'Network timed out.'),
    );
    unawaited(_open(media));
  }

  Future<void> _open(Media media) async {
    // Hoshi knows the subtitles next to a file and draws them itself.
    if (player.platform case final NativePlayer native) {
      await native.setProperty('sub-auto', 'no');
    }
    await player.open(media, play: false);
  }

  static const _openTimeout = Duration(seconds: 30);

  final player = Player(
    configuration: PlayerConfiguration(
      bufferSize: DesktopEngine.bufferMegabytes * 1024 * 1024,
    ),
  );
  late final VideoController video;

  /// Not a broadcast stream: it holds events until someone listens.
  final events = StreamController<VideoEvent>();

  late final List<StreamSubscription<void>> _subscriptions;
  late final Timer _timeout;
  String? _lastProblem;
  var _ready = false;

  void _checkReady() {
    final PlayerState(:duration, :videoParams) = player.state;
    final width = videoParams.dw ?? 0, height = videoParams.dh ?? 0;
    if (_ready || duration == Duration.zero || width == 0 || height == 0) {
      return;
    }
    _ready = true;
    _timeout.cancel();
    events.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: duration,
        size: Size(width.toDouble(), height.toDouble()),
      ),
    );
  }

  /// `video_player` accepts nothing before the video is ready.
  void _send(VideoEvent event) {
    if (_ready && !events.isClosed) events.add(event);
  }

  void _fail(String message) {
    _timeout.cancel();
    if (_ready || events.isClosed) return;
    events.addError(PlatformException(code: 'open', message: message));
  }

  Future<void> dispose() async {
    _timeout.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    // Not awaited: it only completes once someone has listened.
    unawaited(events.close());
    await player.dispose();
  }
}
