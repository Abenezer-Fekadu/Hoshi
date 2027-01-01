import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../library_repository.dart';
import '../preferences/preferences.dart';
import '../sources/source_providers.dart';
import '../sources/video_choice.dart';
import 'brake.dart';
import 'downloaded_files.dart';
import 'hls.dart';

/// A download together with the title it belongs to.
class DownloadItem {
  const DownloadItem(this.row, this.title);

  final Download row;
  final SavedTitle title;

  /// From 0 to 1, or null while the size is not known.
  double? get progress =>
      row.total == 0 ? null : (row.done / row.total).clamp(0, 1).toDouble();
}

extension DownloadKeys on Download {
  TitleKey get titleKey => (sourceId: sourceId, entryId: entryId, type: type);
}

/// Keeps episodes and chapters on this device, a few at a time and in the
/// order they were added. Everything is written down, so the queue goes on
/// where it was when the app opens again.
class DownloadService {
  DownloadService({
    required this._db,
    required this._library,
    required this._client,
    required this._sourceOf,
    required this._root,
    required this._preferences,
    required this._mayUseNetwork,
  });

  static const _patience = Duration(seconds: 30);
  static const _attempts = 3;

  final AppDatabase _db;
  final LibraryRepository _library;
  final http.Client _client;
  final Future<MediaSource> Function(String id) _sourceOf;

  /// Where all downloads are.
  final Future<Directory> Function() _root;
  final AppPreferences Function() _preferences;
  final Future<bool> Function() _mayUseNetwork;

  final _brake = Brake();

  /// In bytes a second.
  double get _limit => _preferences().get(Settings.downloadSpeed) * 1000 * 1000;

  final _jobs = <String, _Job>{};
  Future<void>? _filling;
  var _again = false;
  var _closed = false;

  /// Whether downloads are waiting for a better connection.
  final ValueNotifier<bool> held = ValueNotifier(false);

  /// How much has been moved to another folder, from 0 to 1. Null while
  /// nothing is being moved.
  final ValueNotifier<double?> moving = ValueNotifier(null);

  Stream<List<DownloadItem>> watchAll() {
    final query = _db.select(_db.downloads).join([
      innerJoin(
        _db.titles,
        _db.titles.sourceId.equalsExp(_db.downloads.sourceId) &
            _db.titles.entryId.equalsExp(_db.downloads.entryId),
      ),
    ])..orderBy(_inOrder(_db.downloads));
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          DownloadItem(row.readTable(_db.downloads), row.readTable(_db.titles)),
      ],
    );
  }

  /// Downloads of one title, by unit id.
  Stream<Map<String, Download>> watchTitle(TitleKey key) =>
      (_db.select(_db.downloads)..where((t) => _isOf(t, key))).watch().map(
        (rows) => {for (final row in rows) row.unitId: row},
      );

  List<OrderingTerm> _inOrder($DownloadsTable t) => [
    OrderingTerm.asc(t.addedAt),
    OrderingTerm.asc(t.rowId),
  ];

  /// Those that are there already are left alone, unless they failed.
  Future<void> add(
    TitleKey key,
    MediaEntry entry,
    List<MediaUnit> units, {
    String? quality,
  }) async {
    await _library.remember(key, entry);
    final now = DateTime.now();
    await _db.batch((batch) {
      for (final unit in units) {
        batch.insert(
          _db.downloads,
          DownloadsCompanion.insert(
            sourceId: key.sourceId,
            entryId: key.entryId,
            unitId: unit.id,
            type: key.type,
            unitTitle: unit.title,
            number: Value(unit.number),
            state: DownloadState.waiting,
            addedAt: now,
            quality: Value(quality),
          ),
          onConflict: DoUpdate<$DownloadsTable, Download>(
            (_) => DownloadsCompanion(
              state: const Value(DownloadState.waiting),
              problem: const Value(null),
              quality: Value(quality),
            ),
            where: (old) => old.state.equalsValue(DownloadState.failed),
          ),
        );
      }
    });
    await fill();
  }

  /// Queues the next ones of a title, as many as the person wants.
  Future<void> addAhead(
    TitleKey key,
    MediaDetails details,
    MediaUnit from,
  ) async {
    final preferences = _preferences();
    final most = preferences.get(Settings.downloadAhead).round();
    // Downloads would tell what was opened.
    if (most == 0 || preferences.isPrivate(key.sourceId)) return;
    final index = details.units.indexWhere((unit) => unit.id == from.id);
    if (index < 0) return;
    await add(
      key,
      details.entry,
      details.units.skip(index + 1).take(most).toList(),
    );
  }

  /// Call when the app opens: nothing is running yet, whatever was written
  /// down when it closed.
  Future<void> resumeAfterRestart() async {
    await (_db.update(_db.downloads)..where(
          (t) =>
              t.state.equalsValue(DownloadState.running) &
              t.unitId.isNotIn([for (final job in _jobs.values) job.unitId]),
        ))
        .write(const DownloadsCompanion(state: Value(DownloadState.waiting)));
    await tidy();
    await fill();
  }

  /// Makes this the next one to download.
  Future<void> putFirst(Download row) async {
    final earliest = _db.downloads.addedAt.min();
    final query = _db.selectOnly(_db.downloads)
      ..addColumns([earliest])
      ..where(_db.downloads.state.equalsValue(DownloadState.done).not());
    final first = (await query.getSingle()).read(earliest);
    if (first == null) return;
    await (_db.update(_db.downloads)..where((t) => _is(t, row))).write(
      DownloadsCompanion(
        addedAt: Value(first.subtract(const Duration(seconds: 1))),
      ),
    );
  }

  Future<void> pause(Download row) async {
    await _setState(
      row,
      DownloadState.paused,
      from: [DownloadState.running, DownloadState.waiting],
    );
    await _stop(row);
    await fill();
  }

  Future<void> resume(Download row) async {
    await _setState(
      row,
      DownloadState.waiting,
      from: [DownloadState.paused, DownloadState.failed],
    );
    await fill();
  }

  Future<void> pauseAll() async {
    await (_db.update(_db.downloads)..where(
          (t) => t.state.isInValues([
            DownloadState.running,
            DownloadState.waiting,
          ]),
        ))
        .write(const DownloadsCompanion(state: Value(DownloadState.paused)));
    await Future.wait([for (final job in _jobs.values.toList()) job.stop()]);
    await fill();
  }

  Future<void> resumeAll() async {
    await (_db.update(_db.downloads)..where(
          (t) =>
              t.state.isInValues([DownloadState.paused, DownloadState.failed]),
        ))
        .write(
          const DownloadsCompanion(
            state: Value(DownloadState.waiting),
            problem: Value(null),
          ),
        );
    await fill();
  }

  /// Deletes the files too, however far they are.
  Future<void> remove(Iterable<Download> rows) async {
    for (final given in rows.toList()) {
      // It may have got its folder since somebody looked at it.
      final row =
          await (_db.select(
            _db.downloads,
          )..where((t) => _is(t, given))).getSingleOrNull() ??
          given;
      await (_db.delete(_db.downloads)..where((t) => _is(t, row))).go();
      await _stop(row);
      final folder = await _folder(row);
      if (await folder.exists()) await folder.delete(recursive: true);
      await _leaveNoEmpty(folder.parent);
    }
    await fill();
  }

  /// Removes what was finished since it was downloaded, if the person wants
  /// that.
  Future<void> tidy() async {
    final wish = _preferences().get(Settings.deleteFinished);
    if (wish == DeleteFinished.never) return;
    final query =
        _db.select(_db.downloads).join([
            innerJoin(
              _db.progress,
              _db.progress.sourceId.equalsExp(_db.downloads.sourceId) &
                  _db.progress.entryId.equalsExp(_db.downloads.entryId) &
                  _db.progress.unitId.equalsExp(_db.downloads.unitId),
              useColumns: false,
            ),
          ])
          ..where(
            _db.downloads.state.equalsValue(DownloadState.done) &
                _db.progress.completed &
                _db.progress.updatedAt.isBiggerThan(_db.downloads.addedAt),
          )
          ..orderBy([OrderingTerm.desc(_db.progress.updatedAt)]);
    final rows = await query.map((row) => row.readTable(_db.downloads)).get();
    final kept = <TitleKey, int>{};
    final old = [
      for (final row in rows)
        if (wish == DeleteFinished.now ||
            (kept[row.titleKey] = (kept[row.titleKey] ?? 0) + 1) > 3)
          row,
    ];
    if (old.isNotEmpty) await remove(old);
  }

  // What the reader and the player ask for.

  Future<List<RemoteFile>?> pages(UnitKey key) async {
    final found = await _finished(key);
    if (found == null) return null;
    final (:folder, :files) = found;
    return [for (final name in files.pages) RemoteFile(folder.resolve(name))];
  }

  Future<List<VideoStream>?> streams(UnitKey key) async {
    final found = await _finished(key);
    return found == null ? null : streamsIn(found.folder, found.files);
  }

  /// The title as far as it is on this device, for when its site cannot be
  /// reached.
  Future<MediaDetails?> details(TitleKey key) async {
    final rows =
        await (_db.select(_db.downloads)..where(
              (t) => _isOf(t, key) & t.state.equalsValue(DownloadState.done),
            ))
            .get();
    final title = await _library.watchTitle(key).first;
    if (rows.isEmpty || title == null) return null;
    rows.sort(byNumber);
    return MediaDetails(
      entry: MediaEntry(
        id: key.entryId,
        type: key.type,
        title: title.name,
        cover: await cover(key) ?? title.cover,
      ),
      units: [
        for (final row in rows)
          MediaUnit(id: row.unitId, title: row.unitTitle, number: row.number),
      ],
    );
  }

  Future<({Uri folder, DownloadedFiles files})?> _finished(UnitKey key) async {
    final row =
        await (_db.select(_db.downloads)
              ..where(
                (t) =>
                    t.sourceId.equals(key.sourceId) &
                    t.unitId.equals(key.unitId) &
                    t.state.equalsValue(DownloadState.done),
              )
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    final folder = await _folder(row);
    final files = DownloadedFiles.fromText(row.files);
    final first = files.video ?? files.pages.first;
    // Somebody may have cleared the files away outside the app.
    if (!await File('${folder.path}/$first').exists()) return null;
    return (folder: folder.uri, files: files);
  }

  // The queue

  /// Starts as many as may run. Safe to call at any time.
  Future<void> fill() {
    _again = true;
    return _filling ??= _fill().whenComplete(() => _filling = null);
  }

  Future<void> _fill() async {
    while (_again && !_closed && moving.value == null) {
      _again = false;
      final free = _preferences().get(Settings.atOnce).round() - _jobs.length;
      if (free <= 0) return;
      final waiting =
          await (_db.select(_db.downloads)
                ..where((t) => t.state.equalsValue(DownloadState.waiting))
                ..orderBy([
                  for (final term in _inOrder(_db.downloads)) (_) => term,
                ])
                ..limit(free))
              .get();
      held.value = waiting.isNotEmpty && !await _mayUseNetwork();
      if (held.value || _closed) return;
      for (final row in waiting) {
        final started = await _setState(
          row,
          DownloadState.running,
          from: [DownloadState.waiting],
        );
        if (!started) continue;
        final job = _Job(row.unitId);
        _jobs[_keyOf(row)] = job;
        job.ended = _run(row, job).whenComplete(() {
          _jobs.remove(_keyOf(row));
          unawaited(fill());
        });
      }
    }
  }

  Future<void> _run(Download row, _Job job) async {
    String? problem;
    try {
      final folder = await _makeFolder(row);
      final source = await _sourceOf(row.sourceId);
      final files = row.type == MediaType.manga
          ? await _savePages(row, job, source, folder)
          : await _saveVideo(row, job, source, folder);
      await _keepCover(row.titleKey, folder.parent);
      var bytes = 0;
      await for (final file in folder.list()) {
        if (file is File) bytes += await file.length();
      }
      await _write(
        row,
        DownloadsCompanion(
          state: const Value(DownloadState.done),
          files: Value(files.toText()),
          bytes: Value(bytes),
        ),
      );
      return;
    } on _Stopped {
      return;
    } on SourceException catch (error) {
      problem = error.message;
    } on FileSystemException {
      problem = 'It could not be saved. Is there enough free space?';
    } on http.ClientException {
      problem = 'The connection was lost.';
    } on SocketException {
      problem = 'The connection was lost.';
    } on TimeoutException {
      problem = 'The site stopped answering.';
    } on Object catch (error) {
      debugPrint('Download failed: $error');
      problem = 'Something went wrong.';
    }
    await _write(
      row,
      DownloadsCompanion(
        state: const Value(DownloadState.failed),
        problem: Value(problem),
      ),
    );
  }

  Future<DownloadedFiles> _savePages(
    Download row,
    _Job job,
    MediaSource source,
    Directory folder,
  ) async {
    final pages = await source.pages(row.unitId);
    if (pages.isEmpty) {
      throw const SourceException('This chapter has no pages.');
    }
    String nameOf(int index) => '$index'.padLeft(4, '0');
    // By their name without its ending, which only the picture itself tells.
    final names = {
      await for (final file in folder.list())
        if (file is File && !file.path.endsWith('.part'))
          p.basenameWithoutExtension(file.path): p.basename(file.path),
    };
    var done = 0;
    await _together(
      pages.length,
      _preferences().get(Settings.pagesAtOnce).round(),
      job,
      (index) async {
        final name = nameOf(index);
        names[name] ??= await _savePage(pages[index], folder, name, job);
        done++;
        await _write(
          row,
          DownloadsCompanion(done: Value(done), total: Value(pages.length)),
        );
      },
    );
    return DownloadedFiles(
      pages: [for (var i = 0; i < pages.length; i++) names[nameOf(i)]!],
    );
  }

  /// Does [work] for [count] things, a few [atOnce].
  static Future<void> _together(
    int count,
    int atOnce,
    _Job job,
    Future<void> Function(int index) work,
  ) async {
    var next = 0;
    Future<void> worker() async {
      while (next < count) {
        job.check();
        await work(next++);
      }
    }

    await Future.wait([
      for (var i = 0; i < atOnce; i++) worker(),
    ], eagerError: true).catchError((Object error) {
      // The other workers should not go on for nothing.
      job.stopped = true;
      throw error;
    });
  }

  /// Returns the name of the file.
  Future<String> _savePage(
    RemoteFile page,
    Directory folder,
    String name,
    _Job job,
  ) async {
    final bytes = await _fetch(page, job);
    final type = lookupMimeType('', headerBytes: bytes);
    // Other apps go by the ending.
    final ending = type == null || !type.startsWith('image/')
        ? ''
        : '.${type == 'image/jpeg' ? 'jpg' : extensionFromMime(type)}';
    return _saveBytes(bytes, folder, name, ending);
  }

  /// Under a name of its own until all of it is there.
  static Future<String> _saveBytes(
    List<int> bytes,
    Directory folder,
    String name,
    String ending,
  ) async {
    final partial = File('${folder.path}/$name.part');
    await partial.writeAsBytes(bytes);
    await partial.rename('${folder.path}/$name$ending');
    return '$name$ending';
  }

  /// A small file, asking again a few times.
  Future<Uint8List> _fetch(
    RemoteFile file,
    _Job job, {
    HlsRange? range,
    bool text = false,
  }) async {
    final headers = {
      ...file.headers,
      if (range != null) 'range': 'bytes=${range.from}-${range.until - 1}',
    };
    for (var attempt = 1; ; attempt++) {
      job.check();
      try {
        final response = await _client
            .get(file.url, headers: headers)
            .timeout(_patience);
        job.check();
        final bytes = response.bodyBytes;
        if (bytes.isNotEmpty && (text || !_isText(response.headers))) {
          await _brake.pass(bytes.length, _limit);
          job.check();
          if (response.statusCode == 206 && range != null) return bytes;
          if (response.statusCode == 200 &&
              (range == null || bytes.length >= range.until)) {
            return range == null
                ? bytes
                : Uint8List.sublistView(bytes, range.from, range.until);
          }
        }
        if (attempt == _attempts || response.statusCode == 404) {
          throw SourceException(_refusal(response.statusCode));
        }
      } on http.ClientException {
        if (attempt == _attempts) rethrow;
      } on TimeoutException {
        if (attempt == _attempts) rethrow;
      }
      await Future<void>.delayed(Duration(seconds: attempt * attempt));
    }
  }

  /// Where another app can download an episode. Those can often put together
  /// videos that come in pieces.
  Future<VideoStream> linkTo(UnitKey key, {String? quality}) async {
    final job = _Job(key.unitId);
    final offers = await _findVideos(
      key,
      job,
      await _sourceOf(key.sourceId),
      forOther: true,
    );
    final (:stream, :version) = _choose(offers, quality);
    // The address of one version alone would leave out its sound.
    if (version == null || version.sounds.isNotEmpty) return stream;
    return VideoStream(
      file: RemoteFile(version.url, headers: stream.file.headers),
      label: stream.label,
      height: stream.height,
      subtitles: stream.subtitles,
    );
  }

  /// The versions of an episode to choose from, the best one first.
  Future<List<VideoOffer>> versions(UnitKey key) async =>
      _findVideos(key, _Job(key.unitId), await _sourceOf(key.sourceId));

  VideoOffer _choose(List<VideoOffer> offers, String? wanted) {
    final streams = [for (final offer in offers) offer.stream];
    final chosen = wanted == null
        ? chooseStream(streams, _preferences().get(Settings.downloadQuality))
        : chooseNamed(wanted, streams);
    return offers[streams.indexOf(chosen!)];
  }

  /// Goes past servers that do not answer, or whose videos cannot be saved.
  Future<List<VideoOffer>> _findVideos(
    UnitKey row,
    _Job job,
    MediaSource source, {
    bool forOther = false,
  }) async {
    final preferences = _preferences();
    final choice = ServerChoice.of(preferences, row.sourceId);
    final servers = inOrderOfChoice(
      choice.allowed(await source.servers(row.unitId)),
      chosen: preferences.get(Settings.server(row.sourceId)),
      audio: audioFor(preferences, row.sourceId),
      choice: choice,
    );
    job.check();
    if (servers.isEmpty) {
      final streams = await source.streams(row.unitId);
      return _offersIn(streams, job, forOther: forOther);
    }
    late SourceException problem;
    for (final server in servers) {
      try {
        final streams = await source.streams(row.unitId, server: server.id);
        return await _offersIn(streams, job, forOther: forOther);
      } on SourceException catch (error) {
        problem = error;
      }
    }
    throw problem;
  }

  /// Looks into the streams that are playlists of several versions. One
  /// [forOther] apps may also be something that only those understand.
  Future<List<VideoOffer>> _offersIn(
    List<VideoStream> streams,
    _Job job, {
    required bool forOther,
  }) async {
    job.check();
    if (streams.isEmpty) {
      throw const SourceException('This episode has no video.');
    }
    final offers = <VideoOffer>[];
    Object? problem;
    for (final stream in streams) {
      final address = '${stream.file.url}'.toLowerCase();
      final isDash = address.contains('.mpd');
      if (isDash && !forOther) continue;
      if (isDash || !address.contains('.m3u8')) {
        offers.add((stream: stream, version: null));
        continue;
      }
      try {
        offers.addAll(await _versionsOf(stream, job));
      } on _Stopped {
        rethrow;
      } on Exception catch (error) {
        problem = error;
        if (forOther) offers.add((stream: stream, version: null));
      }
    }
    if (offers.isEmpty) {
      if (problem is SourceException) throw problem;
      throw const SourceException(_cannotKeep);
    }
    return offers;
  }

  Future<List<VideoOffer>> _versionsOf(VideoStream stream, _Job job) async {
    final (text, from) = await _playlist(stream.file, job);
    final versions = readVersions(text, from);
    if (versions.isEmpty) {
      return [
        (
          stream: stream,
          version: HlsVersion(stream.file.url, height: stream.height),
        ),
      ];
    }
    return [
      for (final version in versions)
        (
          stream: VideoStream(
            file: stream.file,
            label: version.height == null && versions.length == 1
                ? stream.label
                : version.label,
            height: version.height ?? stream.height,
            subtitles: stream.subtitles,
          ),
          version: version,
        ),
    ];
  }

  /// The text of a playlist and where it came from in the end, because the
  /// addresses in it begin there.
  Future<(String, Uri)> _playlist(RemoteFile file, _Job job) async {
    final request = http.Request('GET', file.url)..headers.addAll(file.headers);
    final response = await _client.send(request).timeout(_patience);
    final from = switch (response) {
      http.BaseResponseWithUrl(:final url) => url,
      _ => file.url,
    };
    final text = await utf8.decodeStream(response.stream).timeout(_patience);
    job.check();
    if (response.statusCode != 200) {
      throw SourceException(_refusal(response.statusCode));
    }
    if (!isHls(text)) throw const SourceException(_cannotKeep);
    return (text, from);
  }

  /// About how large a version will be, or null.
  Future<int?> sizeOf(VideoOffer offer) async {
    final version = offer.version;
    if (version == null || version.bitrate == 0) return null;
    final (text, from) = await _playlist(
      RemoteFile(version.url, headers: offer.stream.file.headers),
      _Job(''),
    );
    final length = readPieces(text, from).length;
    return version.bitrate * length.inSeconds ~/ 8;
  }

  /// Saves a video that comes in pieces, with a playlist for the player.
  /// Returns the name of that.
  Future<String> _saveInPieces(
    Download row,
    _Job job,
    VideoOffer offer,
    Directory folder,
    String name,
  ) async {
    final (:stream, version: HlsVersion(:url, :sounds)!) = offer;
    final lists = <HlsPieces>[];
    try {
      for (final from in [url, for (final sound in sounds) sound.url]) {
        final (text, base) = await _playlist(
          RemoteFile(from, headers: stream.file.headers),
          job,
        );
        lists.add(readPieces(text, base));
      }
    } on HlsProblem catch (problem) {
      throw SourceException(problem.message);
    } on FormatException {
      throw const SourceException(_cannotKeep);
    }
    final saved = {
      await for (final file in folder.list())
        if (file is File && !file.path.endsWith('.part'))
          p.basenameWithoutExtension(file.path): file,
    };
    final parts = [
      for (final (index, list) in lists.indexed)
        for (final (number, part) in list.parts.indexed)
          (
            list: index,
            part: part,
            name: '$name-$index-${'$number'.padLeft(5, '0')}',
            locked: list.isLocked,
          ),
    ];
    final names = [for (final _ in lists) <HlsPart, String>{}];
    var bytes = 0, done = 0;
    final most = _preferences().get(Settings.piecesAtOnce).round();
    await _together(parts.length, most, job, (index) async {
      final (:list, :part, :name, :locked) = parts[index];
      if (saved[name] case final file?) {
        names[list][part] = p.basename(file.path);
        bytes += await file.length();
      } else {
        final content = await _fetch(
          RemoteFile(part.url, headers: stream.file.headers),
          job,
          range: part.range,
          // Some sites call their pieces something else.
          text: true,
        );
        if (looksLikePage(content)) throw const SourceException(_cannotKeep);
        names[list][part] = await _saveBytes(
          content,
          folder,
          name,
          endingOf(content, part.url, locked: locked),
        );
        bytes += content.length;
      }
      done++;
      await _write(
        row,
        DownloadsCompanion(
          done: Value(bytes),
          // Nobody says how large all of it is.
          total: Value(bytes * parts.length ~/ done),
        ),
      );
    });
    final written = <String>[];
    for (final (index, list) in lists.indexed) {
      final file = '$name-$index.m3u8';
      await File('${folder.path}/$file')
          .writeAsString(writePieces(list, names[index]));
      written.add(file);
    }
    if (written.length == 1) return written.first;
    await File('${folder.path}/$name.m3u8').writeAsString(
      writeVersion(offer.version!, written.first, written.sublist(1)),
    );
    return '$name.m3u8';
  }

  Future<DownloadedFiles> _saveVideo(
    Download row,
    _Job job,
    MediaSource source,
    Directory folder,
  ) async {
    final offers = await _findVideos(
      (sourceId: row.sourceId, unitId: row.unitId),
      job,
      source,
    );
    var offer = _choose(offers, row.quality);
    final stream = offer.stream;
    final path = stream.file.url.path;
    final ending = RegExp(r'\.(mp4|m4v|mkv|webm|ogv|mov|avi|ts)$')
        .firstMatch(path.toLowerCase())?[0];
    // Named after the version, so that parts of two are never mixed.
    final version = '${sha1.convert(utf8.encode(stream.label))}'.substring(
      0,
      8,
    );
    var video = 'video-$version${ending ?? '.mp4'}';
    if (offer.version == null) {
      final file = File('${folder.path}/$video');
      try {
        if (!await file.exists()) {
          await _saveLarge(row, job, stream.file, file);
        }
      } on _InPieces {
        // Nothing in its address gave that away.
        offer = _choose(await _versionsOf(stream, job), row.quality);
      }
    }
    if (offer.version != null) {
      video = await _saveInPieces(row, job, offer, folder, 'video-$version');
    }

    final subtitles = <({String name, String label, String? language})>[];
    for (final (index, track) in stream.subtitles.indexed) {
      job.check();
      try {
        final response = await _client
            .get(track.file.url, headers: track.file.headers)
            .timeout(_patience);
        if (response.statusCode != 200) continue;
        final name = 'subtitles-$index';
        await File('${folder.path}/$name').writeAsBytes(response.bodyBytes);
        subtitles.add((
          name: name,
          label: track.label,
          language: track.language,
        ));
      } on http.ClientException {
        // The episode is worth having without them.
      } on TimeoutException {
        // As above.
      }
    }
    return DownloadedFiles(
      video: video,
      label: offer.stream.label,
      subtitles: subtitles,
    );
  }

  /// Carries on with what an earlier attempt left behind.
  Future<void> _saveLarge(
    Download row,
    _Job job,
    RemoteFile from,
    File file,
  ) async {
    final partial = File('${file.path}.part');
    var have = await partial.exists() ? await partial.length() : 0;
    final request = http.Request('GET', from.url)..headers.addAll(from.headers);
    if (have > 0) request.headers['range'] = 'bytes=$have-';
    final response = await _client.send(request).timeout(_patience);
    if (response.statusCode == 416) {
      // The part is not a beginning of what is there now.
      await response.stream.listen(null).cancel();
      await partial.delete();
      return _saveLarge(row, job, from, file);
    }
    if (response.statusCode != 200 && response.statusCode != 206) {
      await response.stream.listen(null).cancel();
      throw SourceException(_refusal(response.statusCode));
    }
    if (_isPlaylist(response.headers)) {
      await response.stream.listen(null).cancel();
      throw const _InPieces();
    }
    if (_isText(response.headers)) {
      await response.stream.listen(null).cancel();
      throw const SourceException(_cannotKeep);
    }
    if (response.statusCode == 200) have = 0;
    final length = response.contentLength;
    final total = length == null ? 0 : have + length;
    final out = partial.openWrite(
      mode: have > 0 ? FileMode.append : FileMode.write,
    );
    final sinceWritten = Stopwatch()..start();
    try {
      await for (final bytes in response.stream.timeout(_patience)) {
        job.check();
        out.add(bytes);
        have += bytes.length;
        await _brake.pass(bytes.length, _limit);
        if (sinceWritten.elapsedMilliseconds < 500) continue;
        sinceWritten.reset();
        // Also keeps the download from outrunning a slow disk.
        await out.flush();
        await _write(
          row,
          DownloadsCompanion(done: Value(have), total: Value(total)),
        );
      }
    } finally {
      await out.close();
    }
    if (total > 0 && have < total) {
      throw http.ClientException('Ended early', from.url);
    }
    await _write(
      row,
      DownloadsCompanion(done: Value(have), total: Value(have)),
    );
    await partial.rename(file.path);
  }

  static String _refusal(int status) => status == 404 || status == 410
      ? 'The site no longer has this.'
      : 'The site refused the download (HTTP $status).';

  static bool _isText(Map<String, String> headers) =>
      (headers['content-type'] ?? '').startsWith('text/');

  static bool _isPlaylist(Map<String, String> headers) =>
      RegExp('mpegurl').hasMatch(headers['content-type'] ?? '');

  Future<bool> _setState(
    Download row,
    DownloadState state, {
    required List<DownloadState> from,
  }) async =>
      await (_db.update(
        _db.downloads,
      )..where((t) => _is(t, row) & t.state.isInValues(from))).write(
        DownloadsCompanion(state: Value(state), problem: const Value(null)),
      ) >
      0;

  /// Only while it is running: it may have been paused or removed meanwhile.
  Future<void> _write(Download row, DownloadsCompanion values) =>
      (_db.update(_db.downloads)..where(
            (t) => _is(t, row) & t.state.equalsValue(DownloadState.running),
          ))
          .write(values);

  Future<void> _stop(Download row) async => _jobs[_keyOf(row)]?.stop();

  Future<Directory> _folder(Download row, [Directory? root]) async => Directory(
    p.join((root ?? await _root()).path, row.folder ?? _oldName(row)),
  );

  static String _oldName(Download row) =>
      '${sha1.convert(utf8.encode(_keyOf(row)))}'.substring(0, 24);

  /// The folder to download to, under a name that people can read.
  Future<Directory> _makeFolder(Download row) async {
    final root = await _root();
    if (row.folder != null) {
      return (await _folder(row, root)).create(recursive: true);
    }
    // What is half done stays where it is.
    final old = Directory(p.join(root.path, _oldName(row)));
    if (await old.exists()) return old;
    final title = await _library.watchTitle(row.titleKey).first;
    var name = p.join(
      fileNameOf(title?.name ?? 'Untitled'),
      fileNameOf(row.unitTitle),
    );
    final taken = await (_db.select(
      _db.downloads,
    )..where((t) => t.folder.equals(name))).get();
    final folder = Directory(p.join(root.path, name));
    if (taken.isNotEmpty || await folder.exists()) {
      name = '$name [${_oldName(row).substring(0, 6)}]';
    }
    await folder.parent.create(recursive: true);
    await _write(row, DownloadsCompanion(folder: Value(name)));
    return Directory(p.join(root.path, name)).create(recursive: true);
  }

  /// The cover goes next to the chapters, where other apps look for it too.
  static const _coverName = 'cover.jpg';

  /// Saves the cover of a title in its [folder], to have it without a
  /// connection. A download is worth having without one.
  Future<void> _keepCover(TitleKey key, Directory folder) async {
    try {
      if (p.equals(folder.path, (await _root()).path)) return;
      final file = File(p.join(folder.path, _coverName));
      if (await file.exists()) return;
      final cover = (await _library.watchTitle(key).first)?.cover;
      if (cover == null || !cover.url.scheme.startsWith('http')) return;
      final response = await _client
          .get(cover.url, headers: cover.headers)
          .timeout(_patience);
      if (response.statusCode != 200 ||
          response.bodyBytes.isEmpty ||
          _isText(response.headers)) {
        return;
      }
      if (await folder.exists()) await file.writeAsBytes(response.bodyBytes);
    } on Object catch (error) {
      debugPrint('No cover: $error');
    }
  }

  /// Gets the covers of what was downloaded before they were kept.
  Future<void> keepCovers() async {
    if (!await _mayUseNetwork()) return;
    final rows =
        await (_db.select(_db.downloads)..where(
              (t) =>
                  t.state.equalsValue(DownloadState.done) &
                  t.folder.isNotNull(),
            ))
            .get();
    final folders = {
      for (final row in rows) row.titleKey: (await _folder(row)).parent,
    };
    for (final MapEntry(:key, :value) in folders.entries) {
      if (_closed) return;
      await _keepCover(key, value);
    }
  }

  /// The cover of a title as far as it is on this device: the one that was
  /// kept or, for a manga without one, its first page.
  Future<RemoteFile?> cover(TitleKey key) async {
    final rows =
        await (_db.select(_db.downloads)..where(
              (t) => _isOf(t, key) & t.state.equalsValue(DownloadState.done),
            ))
            .get();
    for (final row in rows) {
      if (row.folder == null) continue;
      final folder = (await _folder(row)).parent;
      final file = File(p.join(folder.path, _coverName));
      if (await file.exists()) return RemoteFile(file.uri);
    }
    if ((await _library.watchTitle(key).first)?.cover != null) return null;
    rows.sort(byNumber);
    return rows.isEmpty ? null : pictureOf(rows.first);
  }

  /// The first page of a chapter on this device.
  Future<RemoteFile?> pictureOf(Download row) async =>
      row.type != MediaType.manga
      ? null
      : (await pages((sourceId: row.sourceId, unitId: row.unitId)))
            ?.firstOrNull;

  /// Removes the folder of a title once nothing but its cover is in it.
  Future<void> _leaveNoEmpty(Directory folder, {Directory? root}) async {
    if (p.equals(folder.path, (root ?? await _root()).path)) return;
    try {
      final left = await folder.list().toList();
      if (left case [final File file]
          when p.basename(file.path) == _coverName) {
        await file.delete();
      }
      // Only works for empty folders.
      await folder.delete();
    } on FileSystemException {
      // There is something else in it.
    }
  }

  /// Takes everything along to [to]. [use] makes that the folder from then on.
  /// The old files are deleted after that, so nothing is lost when this is
  /// interrupted.
  Future<void> moveTo(Directory to, Future<void> Function() use) async {
    if (moving.value != null) return;
    moving.value = 0;
    try {
      await _filling;
      for (final job in _jobs.values.toList()) {
        await job.stop();
      }
      await (_db.update(_db.downloads)
            ..where((t) => t.state.equalsValue(DownloadState.running)))
          .write(const DownloadsCompanion(state: Value(DownloadState.waiting)));
      final from = await _root();
      if (p.equals(from.path, to.path)) return;
      await to.create(recursive: true);
      // Says no here rather than halfway.
      final probe = File(p.join(to.path, 'hoshi-can-write.txt'));
      await probe.writeAsString('This can be deleted.');
      await probe.delete();
      if (Platform.isAndroid) {
        // Keeps pages out of the gallery.
        await File(p.join(to.path, '.nomedia'))
            .create()
            .then<void>((_) {}, onError: (_) {});
      }
      final rows = await _db.select(_db.downloads).get();
      final moved = <Directory>[];
      for (final (index, row) in rows.indexed) {
        moving.value = index / rows.length;
        final folder = await _folder(row, from);
        if (!await folder.exists()) continue;
        final target = await _folder(row, to);
        await target.create(recursive: true);
        await for (final file in folder.list()) {
          if (file is! File) continue;
          final copy = await file.copy(
            p.join(target.path, p.basename(file.path)),
          );
          if (await copy.length() != await file.length()) {
            throw FileSystemException('Not all of it was copied', copy.path);
          }
        }
        final cover = File(p.join(folder.parent.path, _coverName));
        if (row.folder != null && await cover.exists()) {
          await cover.copy(p.join(target.parent.path, _coverName));
        }
        moved.add(folder);
      }
      await use();
      for (final folder in moved) {
        await folder.delete(recursive: true);
        await _leaveNoEmpty(folder.parent, root: from);
      }
    } finally {
      moving.value = null;
      await fill();
    }
  }

  static String _keyOf(Download row) =>
      '${row.sourceId}\n${row.entryId}\n${row.unitId}';

  Expression<bool> _is($DownloadsTable t, Download row) =>
      t.sourceId.equals(row.sourceId) &
      t.entryId.equals(row.entryId) &
      t.unitId.equals(row.unitId);

  Expression<bool> _isOf($DownloadsTable t, TitleKey key) =>
      t.sourceId.equals(key.sourceId) & t.entryId.equals(key.entryId);

  Future<void> close() async {
    _closed = true;
    await Future.wait([for (final job in _jobs.values.toList()) job.stop()]);
    held.dispose();
    moving.dispose();
  }
}

const _cannotKeep =
    'This site sends its video in a form that Hoshi cannot save.';

/// A version of an episode. Those that come in pieces say where these are.
typedef VideoOffer = ({VideoStream stream, HlsVersion? version});

/// Whether a site answered with a page instead of what was asked for.
@visibleForTesting
bool looksLikePage(List<int> bytes) => RegExp(
  r'^\s*<(!doctype|html)',
  caseSensitive: false,
).hasMatch(latin1.decode(bytes.take(64).toList()));

/// What the file of a piece has to end with for players to open it.
@visibleForTesting
String endingOf(List<int> bytes, Uri from, {required bool locked}) {
  if (!locked && bytes.length > 8) {
    if (bytes[0] == 0x47) return '.ts';
    final box = latin1.decode(bytes.sublist(4, 8));
    if (const {'ftyp', 'styp', 'moof', 'sidx', 'moov'}.contains(box)) {
      return '.m4s';
    }
    if (latin1.decode(bytes.sublist(0, 3)) == 'ID3' ||
        (bytes[0] == 0xff && bytes[1] & 0xf0 == 0xf0)) {
      return '.aac';
    }
  }
  final known = RegExp(r'\.(ts|m4s|mp4|m4a|aac)$')
      .firstMatch(from.path.toLowerCase());
  return known?[0] ?? (bytes.length == 16 ? '.key' : '.ts');
}

/// [text] as the name of a file or folder on any system.
String fileNameOf(String text) {
  final name = text
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // Windows takes no dots at the end, and names have a limit in bytes.
  var short = name;
  while (utf8.encode(short).length > 120) {
    short = String.fromCharCodes(short.runes.take(short.runes.length - 1));
  }
  short = short.replaceAll(RegExp(r'^\.+|[. ]+$'), '');
  return short.isEmpty ? 'Untitled' : short;
}

int byNumber(Download a, Download b) {
  final numbers = (a.number, b.number);
  return switch (numbers) {
    (final a?, final b?) => a.compareTo(b),
    _ => a.unitTitle.compareTo(b.unitTitle),
  };
}

class _Job {
  _Job(this.unitId);

  final String unitId;
  var stopped = false;
  Future<void> ended = Future.value();

  void check() {
    if (stopped) throw const _Stopped();
  }

  Future<void> stop() {
    stopped = true;
    return ended;
  }
}

/// What was taken for one file is a playlist.
class _InPieces implements Exception {
  const _InPieces();
}

class _Stopped implements Exception {
  const _Stopped();
}
