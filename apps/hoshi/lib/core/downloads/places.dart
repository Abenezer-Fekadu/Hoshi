import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A folder that downloads can be kept in.
class DownloadPlace {
  const DownloadPlace(this.name, this.path, {this.note = ''});

  final String name;

  /// Empty for the app's own folder.
  final String path;
  final String note;
}

typedef DiskSpace = ({int free, int total});

const _channel = MethodChannel('hoshi/storage');

/// The app's own folder, which nobody else can look into on a phone.
Future<Directory> ownDownloadFolder() async => Directory(
  p.join((await getApplicationSupportDirectory()).path, 'downloads'),
);

/// Where downloads can go without asking for more. See [pickPlace] for any
/// other folder.
Future<List<DownloadPlace>> downloadPlaces() async {
  final own = DownloadPlace(
    'Inside Hoshi',
    '',
    note: Platform.isAndroid || Platform.isIOS
        ? 'Other apps cannot see them'
        : (await ownDownloadFolder()).path,
  );
  if (!Platform.isAndroid) return [own];
  final found = await _channel.invokeListMethod<Map<Object?, Object?>>(
    'places',
  );
  return [
    own,
    for (final place in found ?? const <Map<Object?, Object?>>[])
      switch (place['kind']) {
        'shared' => DownloadPlace(
          'The folder “Downloads”',
          place['path']! as String,
          note: 'Other apps can open them, and they stay without Hoshi',
        ),
        'card' => DownloadPlace(
          'Memory card',
          place['path']! as String,
          note: 'Deleted together with Hoshi',
        ),
        _ => DownloadPlace(
          'Phone storage',
          place['path']! as String,
          note: 'For a computer connected by cable. Deleted with Hoshi',
        ),
      },
  ];
}

const _folders = MethodChannel('hoshi/folders');

/// Whether this device lets people choose any folder for downloads.
final canPickPlace = !Platform.isIOS;

/// Why a folder somebody chose cannot be used.
class PlaceProblem implements Exception {
  const PlaceProblem(this.message);

  final String message;
}

/// Lets the person choose a folder, and gives its path. Null when they did not.
/// [allow] asks whether to get the right to write where Android protects it.
Future<String?> pickPlace({required Future<bool> Function() allow}) async {
  if (!Platform.isAndroid) {
    final folder = await FilePicker.pickDirectory(
      dialogTitle: 'Keep downloads in',
    );
    return folder?.toFilePath();
  }
  final found = await _folders.invokeMapMethod<String, Object?>('pickPlace');
  if (found == null) return null;
  final path = found['path']! as String;
  if (path.isEmpty) {
    throw const PlaceProblem(
      'That folder is not on this device. Choose one on the phone or on its '
      'memory card.',
    );
  }
  final folder = placeWithin(path, isEmpty: found['empty']! as bool);
  if (await canWriteTo(folder)) return folder;
  if (!await allow()) return null;
  final allowed = await _folders.invokeMethod<bool>('allowFiles') ?? false;
  if (allowed && await canWriteTo(folder)) return folder;
  throw PlaceProblem(
    allowed
        ? 'This device does not let apps write there. Choose another folder.'
        : 'Without that right it has to be a folder inside Download or '
              'Documents.',
  );
}

/// The folder to use when [chosen] was picked. Downloads are hidden from the
/// gallery, so they do not go between somebody's own pictures.
String placeWithin(String chosen, {required bool isEmpty}) =>
    isEmpty || p.basename(chosen) == 'Hoshi' ? chosen : p.join(chosen, 'Hoshi');

/// Tries it, as asking the system does not tell all of it.
Future<bool> canWriteTo(String path) async {
  final folder = Directory(path);
  final isNew = !await folder.exists();
  try {
    await folder.create(recursive: true);
    final probe = File(p.join(path, 'hoshi-can-write.txt'));
    await probe.writeAsString('This can be deleted.');
    await probe.delete();
    return true;
  } on FileSystemException {
    if (isNew) await folder.delete().then<void>((_) {}, onError: (_) {});
    return false;
  }
}

/// Null where nobody can tell.
Future<DiskSpace?> spaceAt(String path) async {
  try {
    // It may not be there before the first download.
    var folder = Directory(path);
    while (!await folder.exists() && folder.parent.path != folder.path) {
      folder = folder.parent;
    }
    if (Platform.isAndroid) {
      final found = await _channel.invokeListMethod<int>('space', folder.path);
      return found == null ? null : (free: found[0], total: found[1]);
    }
    if (Platform.isLinux || Platform.isMacOS) {
      final answer = await Process.run('df', ['-Pk', folder.path]);
      return readSpace('${answer.stdout}');
    }
  } on Exception {
    // As good as nobody knowing.
  }
  return null;
}

/// What `df -Pk` says, in kilobytes.
DiskSpace? readSpace(String text) {
  final parts = text.trim().split('\n').last.split(RegExp(r'\s+'));
  final numbers = [for (final part in parts) ?int.tryParse(part)];
  return numbers.length < 3
      ? null
      : (total: numbers[0] * 1024, free: numbers[2] * 1024);
}
