import 'dart:async';
import 'dart:io';

import 'package:dart_cast/dart_cast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A television, or something connected to one, in the same network.
class Tv {
  const Tv({required this.id, required this.name, required this.kind});

  final String id;
  final String name;

  /// How it is reached, such as "Chromecast".
  final String kind;

  @override
  bool operator ==(Object other) => other is Tv && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum TvStatus { connected, loading, playing, paused, stopped, gone }

/// A video for a television. [headers] are sent by this device, which passes
/// the video on, because a television cannot send them.
class TvVideo {
  const TvVideo({
    required this.url,
    required this.kind,
    required this.title,
    this.headers = const {},
    this.picture,
    this.from = Duration.zero,
    this.subtitles = const [],
    this.subtitle,
  });

  /// Or the path of a file on this device.
  final Uri url;
  final VideoKind kind;
  final String title;
  final Map<String, String> headers;
  final Uri? picture;
  final Duration from;
  final List<TvSubtitle> subtitles;

  /// The one of [subtitles] to begin with.
  final TvSubtitle? subtitle;
}

typedef TvSubtitle = ({Uri url, String label, String language});

enum VideoKind { hls, mp4, mkv, ts }

/// A television that is connected.
abstract interface class TvSession {
  Tv get tv;
  Stream<TvStatus> get status;
  Stream<Duration> get position;
  Stream<Duration> get duration;

  /// From 0 to 1.
  Stream<double> get volume;

  /// Throws when the television cannot play it.
  Future<void> open(TvVideo video);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Future<void> close();
}

/// Finds televisions. Replaced in tests.
abstract interface class TvFinder {
  /// All that were found so far, each time there is another one. Ends after a
  /// while.
  Stream<List<Tv>> find();

  Future<TvSession> connect(Tv tv);
}

final tvFinderProvider = Provider<TvFinder>((ref) => NetworkTvs());

/// Chromecast, and the many televisions that speak DLNA.
class NetworkTvs implements TvFinder {
  NetworkTvs() {
    CastLogger.setCallback((level, message) {
      // The others name every address, among them those of videos.
      if (level == 'WARNING' || level == 'ERROR') {
        debugPrint('TV: ${message.replaceAll(RegExp(r'https?://\S+'), '…')}');
      }
    });
  }

  final _devices = <String, CastDevice>{};

  static CastService _service() => CastService(
    discoveryProviders: [
      ChromecastDiscoveryProvider(),
      DlnaDiscoveryProvider(),
    ],
    sessionFactory: (device) => device.protocol == CastProtocol.chromecast
        ? ChromecastSession(device: device)
        : DlnaSession.fromDevice(device),
  );

  @override
  Stream<List<Tv>> find() async* {
    final service = _service();
    await CastKeeper.search(on: true);
    try {
      await for (final found in service.startDiscovery(
        timeout: const Duration(seconds: 15),
      )) {
        // One television often answers to both. Chromecast can do more.
        final chromecasts = {
          for (final device in found)
            if (device.protocol == CastProtocol.chromecast)
              device.address.address,
        };
        final kept = [
          for (final device in found)
            if (device.protocol == CastProtocol.chromecast ||
                !chromecasts.contains(device.address.address))
              device,
        ];
        for (final device in kept) {
          _devices[device.id] = device;
        }
        yield [
          for (final device in kept)
            Tv(
              id: device.id,
              name: device.name,
              kind: device.protocol == CastProtocol.chromecast
                  ? 'Chromecast'
                  : 'DLNA',
            ),
        ];
      }
    } finally {
      service.stopDiscovery();
      await service.dispose();
      await CastKeeper.search(on: false);
    }
  }

  @override
  Future<TvSession> connect(Tv tv) async =>
      _Session(tv, await _service().connect(_devices[tv.id]!));
}

class _Session implements TvSession {
  _Session(this.tv, this._session);

  @override
  final Tv tv;
  final CastSession _session;

  @override
  Stream<TvStatus> get status => _session.stateStream.map(
    (state) => switch (state) {
      SessionState.connecting || SessionState.connected => TvStatus.connected,
      SessionState.loading || SessionState.buffering => TvStatus.loading,
      SessionState.playing => TvStatus.playing,
      SessionState.paused => TvStatus.paused,
      SessionState.idle => TvStatus.stopped,
      SessionState.disconnected => TvStatus.gone,
    },
  );

  @override
  Stream<Duration> get position => _session.positionStream;

  @override
  Stream<Duration> get duration => _session.durationStream;

  @override
  Stream<double> get volume => _session.volumeStream;

  @override
  Future<void> open(TvVideo video) {
    CastSubtitle castable(TvSubtitle track) => CastSubtitle(
      url: '${track.url}',
      label: track.label,
      language: track.language,
      format: track.url.path.toLowerCase().endsWith('.srt') ? 'srt' : 'vtt',
    );
    final type = switch (video.kind) {
      VideoKind.hls => CastMediaType.hls,
      VideoKind.mp4 => CastMediaType.mp4,
      VideoKind.mkv => CastMediaType.mkv,
      VideoKind.ts => CastMediaType.mpegTs,
    };
    final subtitles = [for (final track in video.subtitles) castable(track)];
    final chosen = video.subtitle == null
        ? null
        : subtitles[video.subtitles.indexOf(video.subtitle!)];
    return _session.loadMedia(
      video.url.isScheme('file')
          ? CastMedia.file(
              filePath: video.url.toFilePath(),
              type: type,
              title: video.title,
              imageUrl: video.picture?.toString(),
              startPosition: video.from,
              subtitles: subtitles,
              defaultSubtitle: chosen,
            )
          : CastMedia(
              url: '${video.url}',
              type: type,
              httpHeaders: video.headers,
              title: video.title,
              imageUrl: video.picture?.toString(),
              startPosition: video.from,
              subtitles: subtitles,
              defaultSubtitle: chosen,
            ),
    );
  }

  @override
  Future<void> play() => _session.play();

  @override
  Future<void> pause() => _session.pause();

  @override
  Future<void> seek(Duration position) => _session.seek(position);

  @override
  Future<void> setVolume(double volume) => _session.setVolume(volume);

  @override
  Future<void> close() async {
    try {
      await _session.disconnect();
    } finally {
      _session.dispose();
    }
  }
}

/// What Android needs for this: leave to hear televisions answer, and not to
/// stop the app while it passes a video on.
abstract final class CastKeeper {
  // The other side is `CastKeeper.kt`.
  static const _channel = MethodChannel('hoshi/cast');

  static Future<void> search({required bool on}) => _call('search', on);

  /// Shows that something plays on [tv].
  static Future<void> keep(String tv, String title) =>
      _call('keep', {'tv': tv, 'title': title});

  static Future<void> release() => _call('release');

  static Future<void> _call(String method, [Object? argument]) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, argument);
    } on PlatformException catch (error) {
      debugPrint('Android refused "$method": ${error.message}');
    }
  }
}
