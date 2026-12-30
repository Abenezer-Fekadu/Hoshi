import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/download_service.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/sources/video_choice.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart';

const TitleKey _manga = (sourceId: 's', entryId: '/m', type: MediaType.manga);
const TitleKey _anime = (sourceId: 's', entryId: '/v', type: MediaType.anime);

MediaEntry _entry(TitleKey key) =>
    MediaEntry(id: key.entryId, type: key.type, title: 'T');

List<MediaUnit> _units(int count) => [
  for (var i = 1; i <= count; i++)
    MediaUnit(id: 'u$i', title: 'Part $i', number: i.toDouble()),
];

class _Source implements MediaSource {
  _Source(this.site);

  final Uri site;
  var video = 'video.mp4';

  @override
  Future<List<RemoteFile>> pages(String id) async => [
    for (var i = 0; i < 7; i++) RemoteFile(site.resolve('page/$id/$i')),
  ];

  @override
  Future<List<VideoServer>> servers(String id) async => const [];

  @override
  Future<List<VideoStream>> streams(String id, {String? server}) async => [
    VideoStream(
      file: RemoteFile(site.resolve(video), headers: const {'referer': 'x'}),
      label: '720p',
      height: 720,
      subtitles: [
        SubtitleTrack(file: RemoteFile(site.resolve('subs')), label: 'English'),
      ],
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase database;
  late LibraryRepository library;
  late HttpServer server;
  late Directory root;
  late _Source source;
  late DownloadService service;
  late AppPreferences preferences;
  late http.Client client;
  var online = true;
  final requests = <String>[];
  final video = List.generate(300000, (i) => i % 251);

  /// Decides what happens to a request, or null for the usual.
  Future<bool> Function(HttpRequest request)? intercept;

  DownloadService open() => DownloadService(
    db: database,
    library: library,
    client: client,
    sourceOf: (_) async => source,
    root: () async => root,
    preferences: () => preferences,
    mayUseNetwork: () async => online,
  );

  setUp(() async {
    HttpOverrides.global = null;
    online = true;
    intercept = null;
    requests.clear();
    preferences = const AppPreferences();
    database = AppDatabase(NativeDatabase.memory());
    library = LibraryRepository(database);
    client = http.Client();
    root = await Directory.systemTemp.createTemp('hoshi-downloads');
    server = await HttpServer.bind('localhost', 0);
    server.listen((request) async {
      requests.add(request.uri.path);
      if (await intercept?.call(request) ?? false) return;
      final response = request.response;
      if (request.uri.path.startsWith('/video')) {
        final range = request.headers.value('range');
        final from = range == null
            ? 0
            : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
        response
          ..statusCode = from == 0 ? 200 : 206
          ..headers.contentType = ContentType('video', 'mp4')
          ..contentLength = video.length - from
          ..add(video.sublist(from));
      } else {
        response
          ..headers.contentType = ContentType('image', 'png')
          ..add([1, 2, 3]);
      }
      await response.close();
    });
    source = _Source(Uri.parse('http://localhost:${server.port}/'));
    service = open();
  });
  tearDown(() async {
    await service.close();
    client.close();
    await server.close(force: true);
    await database.close();
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<List<Download>> until(bool Function(List<Download> rows) ready) =>
      service
          .watchAll()
          .map((items) => [for (final item in items) item.row])
          .firstWhere(ready)
          .timeout(const Duration(seconds: 15));

  bool allAre(List<Download> rows, DownloadState state) =>
      rows.isNotEmpty && rows.every((row) => row.state == state);

  test('keeps chapters, and knows them without the site', () async {
    await service.add(_manga, _entry(_manga), _units(2));
    final rows = await until((rows) => allAre(rows, DownloadState.done));
    expect(rows.map((row) => (row.done, row.total, row.bytes)), [
      (7, 7, 21),
      (7, 7, 21),
    ]);

    final pages = await service.pages((sourceId: 's', unitId: 'u2'));
    expect(pages, hasLength(7));
    expect(await File.fromUri(pages!.last.url).readAsBytes(), [1, 2, 3]);
    expect(await service.pages((sourceId: 's', unitId: 'u3')), isNull);

    final details = await service.details(_manga);
    expect(details!.units.map((unit) => unit.number), [1, 2]);

    // Asking again downloads nothing.
    requests.clear();
    await service.add(_manga, _entry(_manga), _units(2));
    expect(requests, isEmpty);

    await service.remove(rows);
    expect(await root.list().toList(), isEmpty);
    expect(await service.details(_manga), isNull);
  });

  test('keeps the cover for as long as there is something of it', () async {
    final entry = MediaEntry(
      id: _manga.entryId,
      type: MediaType.manga,
      title: 'A title',
      cover: RemoteFile(Uri.parse('http://localhost:${server.port}/cover')),
    );
    await service.add(_manga, entry, _units(2));
    final rows = await until((rows) => allAre(rows, DownloadState.done));
    final cover = await service.cover(_manga);
    expect(cover!.url.isScheme('file'), isTrue);
    expect(await File.fromUri(cover.url).readAsBytes(), [1, 2, 3]);
    expect((await service.details(_manga))!.entry.cover!.url, cover.url);
    expect(await service.pictureOf(rows.first), isNotNull);

    // One goes, the rest stays.
    await service.remove([rows.first]);
    expect(await service.cover(_manga), isNotNull);
    expect(await service.pages((sourceId: 's', unitId: 'u2')), isNotNull);

    // Those from before get one later.
    await File.fromUri(cover.url).delete();
    expect(await service.cover(_manga), isNull);
    await service.keepCovers();
    expect(await service.cover(_manga), isNotNull);

    await service.remove([rows.last]);
    expect(await root.list().toList(), isEmpty);
  });

  test('a lost connection continues where the video stopped', () async {
    intercept = (request) async {
      if (!request.uri.path.startsWith('/video') ||
          request.headers.value('range') != null) {
        return false;
      }
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket
        ..write('HTTP/1.1 200 OK\r\ncontent-type: video/mp4\r\n')
        ..write('content-length: ${video.length}\r\n\r\n')
        ..add(video.sublist(0, 100000));
      await socket.flush();
      await socket.close();
      return true;
    };
    await service.add(_anime, _entry(_anime), _units(1));
    final failed = await until((rows) => allAre(rows, DownloadState.failed));
    expect(failed.single.problem, 'The connection was lost.');

    await service.resume(failed.single);
    await until((rows) => allAre(rows, DownloadState.done));
    final streams = await service.streams((sourceId: 's', unitId: 'u1'));
    final kept = await File.fromUri(streams!.single.file.url).readAsBytes();
    expect(kept, video);
    expect(streams.single.subtitles.single.label, 'English');
    expect(requests.where((path) => path == '/video.mp4'), hasLength(2));
  });

  test('says when a video cannot be saved', () async {
    source.video = 'video.mpd';
    await service.add(_anime, _entry(_anime), _units(1));
    final rows = await until((rows) => allAre(rows, DownloadState.failed));
    expect(rows.single.problem, contains('cannot save'));
  });

  test('can be paused, and goes on after a restart', () async {
    final hold = Completer<void>();
    intercept = (request) async {
      if (!hold.isCompleted) await hold.future;
      return false;
    };
    await service.add(_manga, _entry(_manga), _units(3));
    final rows = await until(
      (rows) => rows.any((row) => row.state == DownloadState.running),
    );
    // One at a time, in order.
    expect(rows.map((row) => row.state), [
      DownloadState.running,
      DownloadState.waiting,
      DownloadState.waiting,
    ]);
    final paused = service.pauseAll();
    hold.complete();
    await paused;
    await until((rows) => allAre(rows, DownloadState.paused));
    await service.resumeAll();
    await until((rows) => allAre(rows, DownloadState.done));

    // The app was closed in the middle of one.
    await service.close();
    await database
        .update(database.downloads)
        .write(const DownloadsCompanion(state: Value(DownloadState.running)));
    service = open();
    await service.resumeAfterRestart();
    await until((rows) => allAre(rows, DownloadState.done));
  });

  test('one can be moved to the front', () async {
    online = false;
    await service.add(_manga, _entry(_manga), _units(3));
    final rows = await until((rows) => rows.length == 3);
    await service.putFirst(rows.last);
    final order = await until((rows) => rows.first.unitId == 'u3');
    expect(order.map((row) => row.unitId), ['u3', 'u1', 'u2']);
  });

  test('waits for a better connection', () async {
    online = false;
    await service.add(_manga, _entry(_manga), _units(1));
    expect(service.held.value, isTrue);
    expect(requests, isEmpty);
    online = true;
    await service.fill();
    await until((rows) => allAre(rows, DownloadState.done));
    expect(service.held.value, isFalse);
  });

  test('finished ones can clear themselves away', () async {
    await service.add(_manga, _entry(_manga), _units(2));
    await until((rows) => allAre(rows, DownloadState.done));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await library.saveProgress(
      key: _manga,
      entry: _entry(_manga),
      unit: _units(1).single,
      position: 7,
      total: 7,
      completed: true,
    );
    await service.tidy();
    expect(await until((_) => true), hasLength(2));
    preferences = preferences.having(
      Settings.deleteFinished,
      DeleteFinished.now,
    );
    await service.tidy();
    expect((await until((_) => true)).single.unitId, 'u2');
  });

  test('can keep the last three', () async {
    preferences = preferences.having(
      Settings.deleteFinished,
      DeleteFinished.keepThree,
    );
    await service.add(_manga, _entry(_manga), _units(5));
    await until((rows) => rows.length == 5 && allAre(rows, DownloadState.done));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    for (final unit in _units(5)) {
      await library.saveProgress(
        key: _manga,
        entry: _entry(_manga),
        unit: unit,
        position: 7,
        total: 7,
        completed: true,
      );
    }
    await service.tidy();
    expect(await until((_) => true), hasLength(3));
  });

  test('gets the next ones ready', () async {
    final details = MediaDetails(entry: _entry(_manga), units: _units(5));
    Future<void> open(String id) => service.addAhead(
      _manga,
      details,
      details.units.firstWhere((unit) => unit.id == id),
    );
    await open('u2');
    expect(await until((_) => true), isEmpty);
    preferences = preferences.having(Settings.downloadAhead, 3.0);
    await open('u3');
    final rows = await until((rows) => allAre(rows, DownloadState.done));
    expect(rows.map((row) => row.unitId), ['u4', 'u5']);
    preferences = preferences.having(Settings.incognito, true);
    await open('u1');
    expect(await until((_) => true), hasLength(2));
  });

  test('chooses the version to keep', () {
    VideoStream stream(String name, int? height) => VideoStream(
      file: RemoteFile(Uri.parse('https://x.com/$name')),
      label: name,
      height: height,
    );
    final streams = [
      stream('1080p', 1080),
      stream('720p', 720),
      stream('360p', 360),
      stream('Other', null),
    ];
    expect(chooseStream(streams, VideoQuality.best)!.label, '1080p');
    expect(chooseStream(streams, VideoQuality.small)!.label, '360p');
    expect(chooseNamed('720p', streams)!.label, '720p');
    expect(chooseNamed('Other', streams)!.label, 'Other');
    // Another episode may not have it.
    expect(chooseNamed('480p', streams)!.label, '360p');
    expect(chooseNamed('Moon', streams)!.label, '1080p');
  });

  test('names folders so that people find them', () {
    expect(fileNameOf('A/B: C?'), 'A B C');
    expect(fileNameOf('..'), 'Untitled');
    expect(fileNameOf('Vol. 1...'), 'Vol. 1');
    expect(utf8.encode(fileNameOf('星' * 100)).length, lessThanOrEqualTo(120));
  });

  test('takes everything along to another folder', () async {
    await service.add(_manga, _entry(_manga), _units(2));
    await until((rows) => allAre(rows, DownloadState.done));
    const first = (sourceId: 's', unitId: 'u1');
    final before = (await service.pages(first))!;
    expect(before.first.url.toFilePath(), contains('/T/Part 1/'));

    final old = root;
    final to = await Directory.systemTemp.createTemp('moved');
    addTearDown(() => to.delete(recursive: true));
    await service.moveTo(to, () async => root = to);
    final after = (await service.pages(first))!;
    expect(after.first.url.toFilePath(), startsWith(to.path));
    expect(after, hasLength(before.length));
    expect(await old.list().toList(), isEmpty);
    expect(service.moving.value, isNull);

    // Where nobody may write, all stays as it was.
    final file = File('${to.path}/file')..writeAsStringSync('');
    await expectLater(
      service.moveTo(Directory('${file.path}/in'), () async => fail('used')),
      throwsA(isA<FileSystemException>()),
    );
    expect(await service.pages(first), hasLength(before.length));

    final rows = [for (final i in await service.watchAll().first) i.row];
    await service.remove(rows);
    expect(Directory('${to.path}/T').existsSync(), isFalse);
  });

  test('gives another app also videos that come in pieces', () async {
    source.video = 'video.m3u8';
    final stream = await service.linkTo((sourceId: 's', unitId: 'u1'));
    expect(stream.file.url.path, endsWith('.m3u8'));
    expect(stream.file.headers, {'referer': 'x'});
  });
}
