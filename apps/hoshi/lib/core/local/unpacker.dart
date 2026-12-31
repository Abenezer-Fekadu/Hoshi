import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:koni_archive/io.dart';
import 'package:source_api/source_api.dart';

import 'arriving_files.dart';
import 'epub.dart';
import 'file_index.dart';
import 'folders.dart';

/// Takes pictures out of archives into files, in the background.
class Unpacker {
  Unpacker(this._root, {int Function()? keep}) : _keep = keep ?? _six;

  static int _six() => 6;

  /// A folder that the system may empty.
  final Future<Directory> Function() _root;

  /// Chapters that were open last stay unpacked, so they open at once.
  final int Function() _keep;
  static const _list = 'pages.json';

  final _open = <String, Future<List<RemoteFile>>>{};

  /// The pages of [unit], as soon as it is known which ones there are. They
  /// are shown with `ArrivingImage`, since they follow one after the other.
  Future<List<RemoteFile>> pages(LocalUnit unit) async {
    // Pictures that are files already need nothing.
    if (!unit.isArchive && !unit.files.first.ref.startsWith('content:')) {
      return [for (final file in unit.files) RemoteFile(Uri.file(file.ref))];
    }
    final name = '${sha1.convert(utf8.encode(unit.version))}';
    return _open[name] ??= _unpack(unit, name);
  }

  Future<List<RemoteFile>> _unpack(LocalUnit unit, String name) async {
    try {
      return await _start(unit, name);
    } on Object {
      _open.remove(name)?.ignore();
      rethrow;
    }
  }

  Future<List<RemoteFile>> _start(LocalUnit unit, String name) async {
    final root = await _root();
    final folder = Directory('${root.path}/$name');
    List<RemoteFile> at(List<Object?> names) => [
      for (final name in names) RemoteFile(Uri.file('${folder.path}/$name')),
    ];

    final list = File('${folder.path}/$_list');
    if (await list.exists()) {
      await list.setLastModified(DateTime.now());
      _open.remove(name)?.ignore();
      return at(jsonDecode(await list.readAsString()) as List);
    }
    await folder.create(recursive: true);

    final known = Completer<List<RemoteFile>>();
    var paths = const <String>[];
    final left = <String>{};
    void end([Object? error]) {
      _open.remove(name)?.ignore();
      if (error == null) return;
      if (!known.isCompleted) known.completeError(error);
      for (final path in left) {
        failed(path, error);
      }
    }

    final messages = ReceivePort();
    messages.listen((message) async {
      switch (message) {
        case final List<String> names:
          final pages = at(names);
          paths = [for (final page in pages) page.url.toFilePath()];
          paths.forEach(announce);
          left.addAll(paths);
          known.complete(pages);
        case final int index:
          arrived(paths[index]);
          left.remove(paths[index]);
        case (final String problem, final String cause):
          messages.close();
          end(SourceException(problem, cause: cause));
        case null:
          messages.close();
          end(
            left.isNotEmpty || !known.isCompleted
                ? const SourceException(_damaged)
                : null,
          );
          await _tidy(root, folder.path);
      }
    });
    await Isolate.spawn(_work, (
      port: messages.sendPort,
      token: ServicesBinding.rootIsolateToken,
      unit: unit,
      folder: folder.path,
    ), onExit: messages.sendPort);
    return known.future;
  }

  Future<void> _tidy(Directory root, String current) async {
    final folders = <(Directory, DateTime)>[];
    try {
      await for (final entity in root.list()) {
        if (entity is! Directory || entity.path == current) continue;
        if (_open.keys.any(entity.path.endsWith)) continue;
        // Ones that were not finished come first.
        final list = await File('${entity.path}/$_list').stat();
        folders.add((entity, list.modified));
      }
      folders.sort((a, b) => b.$2.compareTo(a.$2));
      for (final (folder, _) in folders.skip(_keep() - 1)) {
        await folder.delete(recursive: true);
      }
    } on FileSystemException catch (error) {
      debugPrint('Old pages could not be removed: $error');
    }
  }

  /// Forgets everything that was unpacked, except what is being unpacked.
  Future<void> clear() async {
    final root = await _root();
    if (_open.isEmpty && await root.exists()) {
      await root.delete(recursive: true);
    }
  }

  /// Writes the first picture of each manga to its path in [covers]. Reports
  /// each one that is there.
  static Stream<String> covers(Map<String, LocalTitle> covers) {
    late final StreamController<String> out;
    final messages = ReceivePort();
    Isolate? isolate;
    out = StreamController(
      onListen: () async {
        messages.listen((message) {
          if (message is String) return out.add(message);
          messages.close();
          out.close().ignore();
        });
        isolate = await Isolate.spawn(_workOnCovers, (
          port: messages.sendPort,
          token: ServicesBinding.rootIsolateToken,
          covers: covers,
        ), onExit: messages.sendPort);
      },
      onCancel: () {
        isolate?.kill();
        messages.close();
      },
    );
    return out.stream;
  }
}

const _damaged = 'This file is damaged and could not be opened.';

/// No page is anywhere near this large. It keeps a broken or hostile file from
/// filling up the memory.
const _mostBytes = 150 << 20;

typedef _Job = ({
  SendPort port,
  RootIsolateToken? token,
  LocalUnit unit,
  String folder,
});

/// Sends the names of the pages, then the number of each page that is written.
Future<void> _work(_Job job) async {
  final (:port, :token, :unit, :folder) = job;
  if (token != null) {
    BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  }
  try {
    final pictures = await _Pictures.open(unit);
    try {
      final names = [
        for (final (index, path) in pictures.paths.indexed)
          '${'${index + 1}'.padLeft(4, '0')}'
              '${path.substring(path.lastIndexOf('.')).toLowerCase()}',
      ];
      Future<void> write(int index) async =>
          File('$folder/${names[index]}')
              .writeAsBytes(await pictures.read(index));

      // When this one can be read, so can the rest. Otherwise the reader can
      // say what is wrong instead of opening.
      final [first, ...rest] = pictures.order;
      await write(first);
      port
        ..send(names)
        ..send(first);
      for (final index in rest) {
        await write(index);
        port.send(index);
      }
      // Says that all of it is there.
      await File('$folder/${Unpacker._list}').writeAsString(jsonEncode(names));
    } finally {
      await pictures.close();
    }
  } on Object catch (error) {
    port.send((_problem(error), '$error'));
  }
  // Listening to the system's side would keep it running.
  Isolate.exit();
}

typedef _CoverJob = ({
  SendPort port,
  RootIsolateToken? token,
  Map<String, LocalTitle> covers,
});

Future<void> _workOnCovers(_CoverJob job) async {
  final (:port, :token, :covers) = job;
  if (token != null) {
    BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  }
  for (final MapEntry(key: path, value: manga) in covers.entries) {
    try {
      final own = manga.cover;
      final pictures = await _Pictures.open(
        own == null
            ? manga.units.first
            : LocalUnit(id: '', title: '', files: [own]),
      );
      try {
        // Renamed at the end, so that half a picture is never shown.
        final file = File('$path.part');
        await file.writeAsBytes(await pictures.read(0));
        await file.rename(path);
        port.send(path);
      } finally {
        await pictures.close();
      }
    } on Object {
      // It is shown without a cover, and opening it says what is wrong.
    }
  }
  Isolate.exit();
}

String _problem(Object error) => switch (error) {
  SourceException(:final message) => message,
  EncryptedArchiveException() =>
    'This file is protected by a password, which Hoshi cannot open.',
  UnsupportedFormatException() || UnsupportedFeatureException() =>
    'This file is packed in a way that Hoshi cannot open.',
  // A limit of the package that reads them.
  CorruptArchiveException(:final message)
      when message.contains('exceeds declared output size') =>
    'This RAR file is one large solid piece, which Hoshi cannot open. Pack it '
        'as CBZ or ZIP instead.',
  ArchiveException() => _damaged,
  FileSystemException(osError: OSError(errorCode: 28)) =>
    'There is no space left on this device.',
  _ => 'This file could not be opened. Scan the folder again if it was moved.',
};

/// The pictures in an archive or folder, in reading order.
class _Pictures {
  _Pictures._(this.paths, this.order, this.read, this.close);

  static Future<_Pictures> open(LocalUnit unit) async {
    if (!unit.isArchive) {
      return _Pictures._(
        [for (final file in unit.files) file.path],
        [for (var i = 0; i < unit.files.length; i++) i],
        (index) async {
          final source = await openFound(unit.files[index]);
          try {
            return await source.read(0, source.length);
          } finally {
            await source.close();
          }
        },
        () async {},
      );
    }
    final source = await openFound(unit.files.single);
    final Archive archive;
    try {
      archive = await Archive.open(source);
    } on Object {
      await source.close();
      rethrow;
    }
    var entries = [
      for (final entry in archive.files)
        if (isPictureName(entry.path)) entry,
    ]..sort((a, b) => compareNatural(a.path, b.path));
    if (unit.files.single.path.toLowerCase().endsWith('.epub')) {
      try {
        entries = await _inBook(archive, entries);
      } on Object {
        await archive.close();
        rethrow;
      }
    }
    if (entries.isEmpty) {
      await archive.close();
      throw const SourceException('There are no pictures in this file.');
    }
    final places = {for (final (index, entry) in entries.indexed) entry: index};
    // RAR and 7z can pack everything as one piece, and going back in it means
    // starting over. The last one makes the reader go through all of it once,
    // and it then has the others at hand.
    final inOrder = [for (final entry in archive.entries) ?places[entry]];
    if (archive.format.name != 'zip') inOrder.insert(0, inOrder.removeLast());
    return _Pictures._(
      [for (final entry in entries) entry.path],
      inOrder,
      (index) => archive.readBytes(entries[index], maxSize: _mostBytes),
      archive.close,
    );
  }

  /// [pictures] as the EPUB in [archive] has them, or as they are when it does
  /// not say.
  static Future<List<ArchiveEntry>> _inBook(
    Archive archive,
    List<ArchiveEntry> pictures,
  ) async {
    final files = {for (final entry in archive.files) entry.path: entry};
    final pages = await epubPages(
      [for (final picture in pictures) picture.path],
      (path) async => switch (files[path]) {
        final file? => utf8.decode(
          await archive.readBytes(file, maxSize: 8 << 20),
          allowMalformed: true,
        ),
        null => null,
      },
    );
    return pages.isEmpty ? pictures : [for (final page in pages) files[page]!];
  }

  final List<String> paths;

  /// The quickest order to read them in.
  final List<int> order;
  final Future<Uint8List> Function(int index) read;
  final Future<void> Function() close;
}
