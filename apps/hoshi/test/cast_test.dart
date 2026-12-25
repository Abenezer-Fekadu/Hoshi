import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/cast/tv.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/downloads.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/cast/cast_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

const TitleKey _key = (sourceId: 's', entryId: 'show', type: MediaType.anime);
const _details = MediaDetails(
  entry: MediaEntry(id: 'show', type: MediaType.anime, title: 'Show'),
  units: [
    MediaUnit(id: 'e1', title: 'Episode 1', number: 1),
    MediaUnit(id: 'e2', title: 'Episode 2', number: 2),
  ],
);
const _tv = Tv(id: 'tv', name: 'Living room', kind: 'Chromecast');

class _Source implements MediaSource {
  @override
  Future<List<VideoServer>> servers(String unitId) async => const [
    VideoServer(id: 'a', name: 'A'),
    VideoServer(id: 'b', name: 'B'),
  ];

  @override
  Future<List<VideoStream>> streams(String unitId, {String? server}) async => [
    VideoStream(
      file: RemoteFile(
        Uri.parse('https://example.com/$unitId/$server.m3u8'),
        headers: const {'Referer': 'https://example.com/'},
      ),
      label: '720p',
      subtitles: [
        SubtitleTrack(
          file: RemoteFile(
            Uri.parse('https://example.com/en'),
            headers: const {'Referer': 'https://example.com/'},
          ),
          label: 'English',
          language: 'en',
        ),
      ],
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Tv implements TvFinder, TvSession {
  final opened = <TvVideo>[];
  final broken = <String>{};
  var closed = false;
  final _status = StreamController<TvStatus>.broadcast(sync: true);
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _duration = StreamController<Duration>.broadcast(sync: true);

  @override
  Tv get tv => _tv;

  @override
  Future<TvSession> connect(Tv tv) async => this;

  @override
  Stream<TvStatus> get status => _status.stream;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get duration => _duration.stream;
  @override
  Stream<double> get volume => const Stream.empty();

  @override
  Future<void> open(TvVideo video) async {
    if (broken.any(video.url.path.contains)) throw StateError('Bad format');
    opened.add(video);
    _status.add(TvStatus.playing);
  }

  void at(int seconds, {int of = 1000}) {
    _duration.add(Duration(seconds: of));
    _position.add(Duration(seconds: seconds));
  }

  @override
  Future<void> close() async => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late _Tv tv;
  late ProviderContainer container;
  late Directory temp;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tv = _Tv();
    temp = await Directory.systemTemp.createTemp('hoshi_cast');
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        sourceProvider.overrideWith((ref, id) => _Source()),
        tvFinderProvider.overrideWithValue(tv),
        castFolderProvider.overrideWithValue(() async => temp),
        downloadFolderProvider.overrideWithValue(() async => temp),
        httpClientProvider.overrideWithValue(
          MockClient(
            (_) async =>
                http.Response('WEBVTT\n\n00:01.000 --> 00:02.000', 200),
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
      await temp.delete(recursive: true);
    });
  });

  CastController controller() => container.read(castProvider.notifier);
  CastState cast() => container.read(castProvider);
  Future<UnitProgress?> saved(String unit) async {
    await pumpEventQueue();
    return (await container
        .read(libraryRepositoryProvider)
        .watchProgress(_key)
        .first)[unit];
  }

  test('an episode plays on the TV and its place is kept', () async {
    await controller().link(_tv);
    await controller().play(
      _key,
      _details,
      0,
      from: const Duration(seconds: 90),
    );
    final video = tv.opened.single;
    expect('${video.url}', 'https://example.com/e1/a.m3u8');
    expect(video.kind, VideoKind.hls);
    expect(video.headers, contains('Referer'));
    expect(video.from, const Duration(seconds: 90));
    // The TV could not send the header, so it gets a file instead.
    expect(video.subtitle!.url.isScheme('file'), isTrue);
    expect(video.subtitle!.language, 'en');
    expect(cast().isPlaying, isTrue);

    tv.at(120);
    expect((await saved('e1'))!.position, 120);
    await controller().unlink();
    expect((cast().tv, tv.closed), (null, true));
    expect(controller().takeLast(), (key: _key, index: 0));
    expect(controller().takeLast(), isNull);
  });

  test('the next episode follows, and another server is tried', () async {
    await controller().link(_tv);
    await controller().play(_key, _details, 0);
    tv.broken.add('e2/a');
    tv
      ..at(995)
      .._status.add(TvStatus.stopped);
    await pumpEventQueue();
    while (tv.opened.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect((await saved('e1'))!.completed, isTrue);
    expect(cast().unit!.id, 'e2');
    expect('${tv.opened.last.url}', 'https://example.com/e2/b.m3u8');
  });

  test('stopping halfway is not the end of an episode', () async {
    await controller().link(_tv);
    await controller().play(_key, _details, 0);
    tv
      ..at(300)
      .._status.add(TvStatus.stopped);
    await pumpEventQueue();
    expect((cast().unit!.id, cast().status), ('e1', TvStatus.stopped));
    expect((await saved('e1'))!.completed, isFalse);
  });

  test('says so when nothing plays, and when the TV goes', () async {
    await controller().link(_tv);
    tv.broken.add('e1');
    await controller().play(_key, _details, 0);
    expect(cast().problem, 'Living room cannot play this episode.');
    tv._status.add(TvStatus.gone);
    await pumpEventQueue();
    expect((cast().tv, cast().lost), (null, _tv));
    controller().acceptLoss();
    expect(cast().lost, isNull);
  });

  test('a video without an ending is looked at', () async {
    Future<VideoKind> kind(String body, [String type = 'text/plain']) => kindOf(
      MockClient(
        (_) async => http.Response(body, 200, headers: {'content-type': type}),
      ),
      Uri.parse('https://example.com/play?id=3'),
      const {},
    );
    expect(await kind('#EXTM3U\n'), VideoKind.hls);
    expect(await kind('x', 'video/x-matroska'), VideoKind.mkv);
    expect(await kind('x', 'video/mp4'), VideoKind.mp4);
  });
}
