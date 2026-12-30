import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/download_service.dart';
import 'package:hoshi/core/downloads/hls.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart';

const TitleKey _key = (sourceId: 's', entryId: '/v', type: MediaType.anime);
const _entry = MediaEntry(id: '/v', type: MediaType.anime, title: 'T');
const _unit = MediaUnit(id: 'u', title: 'Episode 1', number: 1);
const UnitKey _unitKey = (sourceId: 's', unitId: 'u');

const _master = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=640x360,CODECS="avc1.4d401e,mp4a.40.2",AUDIO="a"
low/list.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=3000000,AVERAGE-BANDWIDTH=2000000,RESOLUTION=1280x720,AUDIO="a"
/high/list.m3u8?token=1
#EXT-X-STREAM-INF:BANDWIDTH=1500000,RESOLUTION=1280x720
/other/list.m3u8
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="a",NAME="Japanese, original",LANGUAGE="ja",DEFAULT=YES,URI="sound/ja.m3u8"
#EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="s",NAME="English",URI="subs.m3u8"
''';

const _pieces = '''
#EXTM3U
#EXT-X-TARGETDURATION:6
#EXT-X-MEDIA-SEQUENCE:7
#EXT-X-KEY:METHOD=AES-128,URI="key?id=1",IV=0x01
#EXT-X-MAP:URI="start.mp4",BYTERANGE="10@0"
#EXTINF:6.0,
#EXT-X-BYTERANGE:100@10
all.mp4
#EXTINF:3.5,
#EXT-X-BYTERANGE:50
all.mp4
#EXT-X-PROGRAM-DATE-TIME:2020-01-01T00:00:00Z
#EXT-X-ENDLIST
''';

class _Source implements MediaSource {
  _Source(this.file);

  final Uri file;

  @override
  Future<List<VideoServer>> servers(String id) async => const [];

  @override
  Future<List<VideoStream>> streams(String id, {String? server}) async => [
    VideoStream(
      file: RemoteFile(file, headers: const {'referer': 'x'}),
      label: 'HLS',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final from = Uri.parse('https://x.com/v/master.m3u8');

  test('reads the versions, the best one first', () {
    final [high, low] = readVersions(_master, from);
    expect((high.label, high.bitrate), ('720p', 2000000));
    expect('${high.url}', 'https://x.com/high/list.m3u8?token=1');
    expect(high.sounds.single.name, 'Japanese, original');
    expect('${high.sounds.single.url}', 'https://x.com/v/sound/ja.m3u8');
    expect(low.label, '360p');
    expect(readVersions(_pieces, from), isEmpty);
  });

  test('reads the pieces and writes them with other names', () {
    final pieces = readPieces(_pieces, from);
    expect(pieces.length, const Duration(milliseconds: 9500));
    final parts = pieces.parts.toList();
    expect(parts.map((part) => part.url.path), [
      '/v/key',
      '/v/start.mp4',
      '/v/all.mp4',
      '/v/all.mp4',
    ]);
    expect(parts.map((part) => part.range), [
      null,
      (from: 0, until: 10),
      (from: 10, until: 110),
      (from: 110, until: 160),
    ]);
    expect(
      writePieces(pieces, {for (final (i, part) in parts.indexed) part: 'f$i'}),
      '''
#EXTM3U
#EXT-X-TARGETDURATION:6
#EXT-X-MEDIA-SEQUENCE:7
#EXT-X-KEY:METHOD=AES-128,URI="f0",IV=0x01
#EXT-X-MAP:URI="f1"
#EXTINF:6.0,
f2
#EXTINF:3.5,
f3
#EXT-X-ENDLIST
''',
    );
  });

  test('says what cannot be kept', () {
    void refuses(String text) =>
        expect(() => readPieces(text, from), throwsA(isA<HlsProblem>()));
    refuses(_pieces.replaceFirst('#EXT-X-ENDLIST', ''));
    refuses(_pieces.replaceFirst('AES-128', 'SAMPLE-AES'));
    refuses('#EXTM3U\n#EXT-X-ENDLIST');
  });

  test('knows pieces by their beginning', () {
    final url = Uri.parse('https://x.com/a.jpg');
    expect(endingOf([0x47, ...List.filled(20, 0)], url, locked: false), '.ts');
    expect(
      endingOf([0, 0, 0, 1, ...'moof'.codeUnits, 0], url, locked: false),
      '.m4s',
    );
    expect(endingOf(List.filled(16, 1), url, locked: true), '.key');
    expect(looksLikePage('\n<!DOCTYPE html>'.codeUnits), isTrue);
  });

  test('keeps a video in pieces that plays without the site', () async {
    HttpOverrides.global = null;
    final site = await Directory.systemTemp.createTemp('hls-site');
    final root = await Directory.systemTemp.createTemp('hls-kept');
    // Two versions, the sound of both apart, and everything encrypted.
    File('${site.path}/key').writeAsBytesSync(List.generate(16, (i) => i));
    File('${site.path}/keyinfo').writeAsStringSync('key\n${site.path}/key\n');
    final made = await Process.run('ffmpeg', [
      ...['-v', 'error', '-f', 'lavfi', '-i', 'testsrc2=s=640x360:r=10:d=6'],
      ...['-f', 'lavfi', '-i', 'sine=d=6'],
      ...['-filter_complex', '[0:v]split[a][b];[b]scale=320:180[c]'],
      ...['-map', '[a]', '-map', '[c]', '-map', '1:a', '-g', '20'],
      ...[
        '-c:v',
        'mpeg2video',
        '-b:v:0',
        '600k',
        '-b:v:1',
        '200k',
        '-c:a',
        'aac',
      ],
      ...['-f', 'hls', '-hls_time', '2', '-hls_playlist_type', 'vod'],
      ...['-hls_key_info_file', '${site.path}/keyinfo'],
      ...['-var_stream_map', 'v:0,agroup:s v:1,agroup:s a:0,agroup:s'],
      ...['-master_pl_name', 'master.m3u8', '${site.path}/list%v.m3u8'],
    ]);
    expect(made.stderr, isEmpty);
    final asked = <String>[];
    final server = await HttpServer.bind('localhost', 0);
    server.listen((request) async {
      final name = request.uri.pathSegments.last;
      asked.add('$name ${request.headers.value('referer')}');
      request.response.add(await File('${site.path}/$name').readAsBytes());
      await request.response.close();
    });
    final database = AppDatabase(NativeDatabase.memory());
    final client = http.Client();
    final service = DownloadService(
      db: database,
      library: LibraryRepository(database),
      client: client,
      sourceOf: (_) async =>
          _Source(Uri.parse('http://localhost:${server.port}/master.m3u8')),
      root: () async => root,
      preferences: () => const AppPreferences(),
      mayUseNetwork: () async => true,
    );
    addTearDown(() async {
      await service.close();
      client.close();
      await server.close(force: true);
      await database.close();
      await site.delete(recursive: true);
      await root.delete(recursive: true);
    });

    final offers = await service.versions(_unitKey);
    expect(offers.map((offer) => offer.stream.label), ['360p', '180p']);
    expect(await service.sizeOf(offers.last), greaterThan(10000));

    asked.clear();
    await service.add(_key, _entry, [_unit], quality: '180p');
    final [row] = await service
        .watchAll()
        .map((items) => [for (final item in items) item.row])
        .firstWhere(
          (rows) => rows.every(
            (row) =>
                row.state == DownloadState.done ||
                row.state == DownloadState.failed,
          ),
        );
    expect(row.problem, isNull);
    expect(row.done, row.total);
    expect(asked.where((line) => line.startsWith('list0')), isEmpty);
    expect(asked, everyElement(endsWith(' x')));

    // Another player opens it without the site.
    await server.close(force: true);
    final [stream] = (await service.streams(_unitKey))!;
    expect(stream.label, '180p');
    final seen = await Process.run('ffprobe', [
      ...['-v', 'error', '-allowed_extensions', 'ALL', '-count_frames'],
      ...['-show_entries', 'stream=codec_type,height,nb_read_frames'],
      ...['-of', 'csv=p=0', stream.file.url.toFilePath()],
    ]);
    expect(seen.stderr, isEmpty);
    expect(seen.stdout, contains('video,180,60'));
    expect(seen.stdout, contains('audio'));
  }, skip: Process.runSync('which', ['ffmpeg']).exitCode != 0);
}
