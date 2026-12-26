import 'dart:io';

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

/// Where downloads can go without asking for more. On computers any folder can
/// be chosen, so this is only the first one.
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
