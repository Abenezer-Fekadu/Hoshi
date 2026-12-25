import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koni_archive/io.dart';
import 'package:path_provider/path_provider.dart';
import 'package:source_api/source_api.dart' show SourceException;

import 'file_index.dart';

final foldersProvider = Provider<Folders>(
  (ref) => Platform.isAndroid ? const AndroidFolders() : const PathFolders(),
);

/// Reaches folders that the person chose, however the system does that.
abstract interface class Folders {
  /// Where files have to be, on systems that do not let people choose.
  Future<String?> get fixed;

  /// Whether that is so here.
  bool get isFixed;

  /// Null when the person changed their mind. The answer can be stored.
  Future<String?> pick();

  String nameOf(String folder);

  /// All files in it and below. Throws a [SourceException] when the folder is
  /// gone or may not be read any more.
  Future<List<FoundFile>> list(String folder);

  Future<void> forget(String folder);
}

/// Opens a file that [Folders.list] found. Also works in other isolates.
Future<ByteSource> openFound(FoundFile file) => file.ref.startsWith('content:')
    ? _AndroidFile.open(file.ref)
    : FileByteSource.open(file.ref);

/// How many folders below the chosen one are looked at.
const _depth = 6;

class PathFolders implements Folders {
  const PathFolders();

  @override
  bool get isFixed => Platform.isIOS;

  /// Other apps can put files into the app's own folder there.
  @override
  Future<String?> get fixed async =>
      Platform.isIOS ? (await getApplicationDocumentsDirectory()).path : null;

  @override
  Future<String?> pick() async =>
      (await FilePicker.pickDirectory(dialogTitle: 'Choose the folder'))
          ?.toFilePath();

  @override
  String nameOf(String folder) => Platform.isIOS
      ? 'On My iPhone, Hoshi'
      : Uri.directory(folder).pathSegments
            .lastWhere((part) => part.isNotEmpty, orElse: () => folder);

  @override
  Future<List<FoundFile>> list(String folder) async {
    final found = <FoundFile>[];
    Future<void> visit(Directory directory, String path, int depth) async {
      await for (final entity in directory.list()) {
        final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        if (name.startsWith('.')) continue;
        final below = path.isEmpty ? name : '$path/$name';
        // Links could lead round in circles.
        if (entity is Directory && depth < _depth) {
          await visit(entity, below, depth + 1);
        } else if (entity is File) {
          final about = await entity.stat();
          found.add(
            FoundFile(
              below,
              entity.path,
              size: about.size,
              modified: about.modified.millisecondsSinceEpoch,
            ),
          );
        }
      }
    }

    try {
      await visit(Directory(folder), '', 0);
    } on FileSystemException catch (error) {
      throw SourceException(
        '“${nameOf(folder)}” could not be read. Is it still there?',
        cause: error,
      );
    }
    return found;
  }

  @override
  Future<void> forget(String folder) async {}
}

const _folders = MethodChannel('hoshi/folders');
const _files = MethodChannel('hoshi/files');

/// Android shows its own dialog for folders, and then lets the app read that
/// one folder and nothing else. The other side is `Folders.kt`.
class AndroidFolders implements Folders {
  const AndroidFolders();

  @override
  bool get isFixed => false;

  @override
  Future<String?> get fixed async => null;

  @override
  Future<String?> pick() async {
    try {
      return await _folders.invokeMethod<String>('pick');
    } on PlatformException catch (error) {
      throw SourceException(
        'This phone has no app for choosing a folder.',
        cause: error,
      );
    }
  }

  /// Ends in something like "primary:Books/Manga".
  @override
  String nameOf(String folder) =>
      Uri.decodeComponent(folder.split('/').last)
          .split(RegExp('[/:]'))
          .lastWhere((s) => s.isNotEmpty, orElse: () => folder);

  @override
  Future<List<FoundFile>> list(String folder) async {
    try {
      final found = await _files.invokeListMethod<Object?>('list', {
        'folder': folder,
        'depth': _depth,
      });
      return [
        for (final file in found ?? const <Object?>[])
          FoundFile.fromJson((file! as List).cast()),
      ];
    } on PlatformException catch (error) {
      throw SourceException(
        '“${nameOf(folder)}” could not be read. Choose it again if it was '
        'moved.',
        cause: error,
      );
    }
  }

  @override
  Future<void> forget(String folder) =>
      _folders.invokeMethod<void>('forget', folder);
}

class _AndroidFile implements ByteSource {
  _AndroidFile(this._handle, this.length);

  static Future<_AndroidFile> open(String ref) async {
    final opened = await _files.invokeListMethod<int>('open', ref);
    return _AndroidFile(opened![0], opened[1]);
  }

  final int _handle;
  var _closed = false;

  @override
  final int length;

  @override
  String? get name => null;

  @override
  Future<Uint8List> read(int offset, int length) async {
    if (offset + length > this.length) {
      throw UnexpectedEofException('Past the end of the file', offset: offset);
    }
    if (_closed) throw ArchiveClosedException('Read after closing');
    final bytes = await _files.invokeMethod<Uint8List>('read', [
      _handle,
      offset,
      length,
    ]);
    return bytes!;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _files.invokeMethod<void>('close', _handle);
  }
}
