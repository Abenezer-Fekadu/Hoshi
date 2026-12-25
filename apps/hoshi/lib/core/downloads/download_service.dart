import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart';

import '../database/database.dart';
import '../library_repository.dart';
import '../preferences/preferences.dart';
import '../sources/source_providers.dart';
import '../sources/video_choice.dart';
import 'downloaded_files.dart';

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

  final _jobs = <String, _Job>{};
  Future<void>? _filling;
  var _again = false;
  var _closed = false;

  /// Whether downloads are waiting for a better connection.
  final ValueNotifier<bool> held = ValueNotifier(false);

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
    List<MediaUnit> units,
  ) async {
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
          ),
          onConflict: DoUpdate<$DownloadsTable, Download>(
            (_) => const DownloadsCompanion(
              state: Value(DownloadState.waiting),
              problem: Value(null),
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
    if (most == 0 || preferences.get(Settings.incognito)) return;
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
    for (final row in rows.toList()) {
      await (_db.delete(_db.downloads)..where((t) => _is(t, row))).go();
      await _stop(row);
      final folder = await _folder(row);
      if (await folder.exists()) await folder.delete(recursive: true);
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
        cover: title.cover,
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
    while (_again && !_closed) {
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
      final folder = await _folder(row);
      await folder.create(recursive: true);
      final source = await _sourceOf(row.sourceId);
      final files = row.type == MediaType.manga
          ? await _savePages(row, job, source, folder)
          : await _saveVideo(row, job, source, folder);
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
    var done = 0;
    var next = 0;
    Future<void> worker() async {
      while (next < pages.length) {
        job.check();
        final index = next++;
        final file = File('${folder.path}/${nameOf(index)}');
        if (!await file.exists()) await _savePage(pages[index], file, job);
        done++;
        await _write(
          row,
          DownloadsCompanion(done: Value(done), total: Value(pages.length)),
        );
      }
    }

    await Future.wait([
      for (var i = _preferences().get(Settings.pagesAtOnce); i > 0; i--)
        worker(),
    ], eagerError: true).catchError((Object error) {
      // The other workers should not go on for nothing.
      job.stopped = true;
      throw error;
    });
    return DownloadedFiles(
      pages: [for (var i = 0; i < pages.length; i++) nameOf(i)],
    );
  }

  Future<void> _savePage(RemoteFile page, File file, _Job job) async {
    for (var attempt = 1; ; attempt++) {
      job.check();
      try {
        final response = await _client
            .get(page.url, headers: page.headers)
            .timeout(_patience);
        job.check();
        if (response.statusCode == 200 &&
            response.bodyBytes.isNotEmpty &&
            !_isText(response.headers)) {
          final partial = File('${file.path}.part');
          await partial.writeAsBytes(response.bodyBytes);
          await partial.rename(file.path);
          return;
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

  /// Goes past servers that do not answer, or only send videos in pieces.
  Future<VideoStream> _chooseVideo(
    Download row,
    _Job job,
    MediaSource source,
  ) async {
    final preferences = _preferences();
    final quality = preferences.get(Settings.downloadQuality);
    final choice = ServerChoice.of(preferences);
    final servers = inOrderOfChoice(
      choice.allowed(await source.servers(row.unitId)),
      chosen: preferences.get(Settings.server(row.sourceId)),
      audio: preferences.get(Settings.audio),
      choice: choice,
    );
    job.check();
    if (servers.isEmpty) {
      final streams = await source.streams(row.unitId);
      job.check();
      return chooseDownload(streams, quality);
    }
    late SourceException problem;
    for (final server in servers) {
      try {
        final streams = await source.streams(row.unitId, server: server.id);
        job.check();
        return chooseDownload(streams, quality);
      } on SourceException catch (error) {
        problem = error;
      }
    }
    throw problem;
  }

  Future<DownloadedFiles> _saveVideo(
    Download row,
    _Job job,
    MediaSource source,
    Directory folder,
  ) async {
    final stream = await _chooseVideo(row, job, source);
    final path = stream.file.url.path;
    final ending = RegExp(r'\.(mp4|m4v|mkv|webm|ogv|mov|avi|ts)$')
        .firstMatch(path.toLowerCase())?[0];
    // Named after the version, so that parts of two are never mixed.
    final version = '${sha1.convert(utf8.encode(stream.label))}'.substring(
      0,
      8,
    );
    final file = File('${folder.path}/video-$version${ending ?? '.mp4'}');
    if (!await file.exists()) await _saveLarge(row, job, stream.file, file);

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
      video: file.uri.pathSegments.last,
      label: stream.label,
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
    if (_isText(response.headers) || _isPlaylist(response.headers)) {
      await response.stream.listen(null).cancel();
      throw const SourceException(_inPieces);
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
      RegExp('mpegurl|dash').hasMatch(headers['content-type'] ?? '');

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

  Future<Directory> _folder(Download row) async {
    final name = '${sha1.convert(utf8.encode(_keyOf(row)))}'.substring(0, 24);
    return Directory('${(await _root()).path}/$name');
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
  }
}

const _inPieces =
    'This site sends its videos in small pieces, which cannot be downloaded '
    'yet.';

/// The version of an episode to download.
@visibleForTesting
VideoStream chooseDownload(List<VideoStream> streams, VideoQuality quality) {
  if (streams.isEmpty) {
    throw const SourceException('This episode has no video.');
  }
  final whole = [
    for (final stream in streams)
      if (!RegExp(r'\.(m3u8|mpd)$').hasMatch(stream.file.url.path)) stream,
  ];
  if (whole.isEmpty) throw const SourceException(_inPieces);
  return chooseStream(whole, quality)!;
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

class _Stopped implements Exception {
  const _Stopped();
}
