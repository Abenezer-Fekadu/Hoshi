import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../preferences/preferences.dart';
import 'backup_service.dart';

final backupFolderProvider = Provider<Future<Directory> Function()>(
  (ref) =>
      () async =>
          Directory('${(await getApplicationSupportDirectory()).path}/backups'),
);

class KeptBackup {
  const KeptBackup(this._file, this.at, this.bytes);

  final File _file;
  final DateTime at;
  final int bytes;

  bool get beforeRestore => _file.path.endsWith('-before.json');
}

/// Backups that the app makes by itself, the newest first.
final keptBackupsProvider =
    AsyncNotifierProvider<KeptBackups, List<KeptBackup>>(KeptBackups.new);

class KeptBackups extends AsyncNotifier<List<KeptBackup>> {
  static const most = 5;

  Future<void>? _making;

  @override
  Future<List<KeptBackup>> build() async {
    final folder = await ref.watch(backupFolderProvider)();
    if (!await folder.exists()) return const [];
    final found = <KeptBackup>[];
    await for (final file in folder.list()) {
      if (file is! File || !file.path.endsWith('.json')) continue;
      final time = RegExp(r'^(\d+)').firstMatch(file.uri.pathSegments.last)?[1];
      if (time == null) continue;
      found.add(
        KeptBackup(
          file,
          DateTime.fromMillisecondsSinceEpoch(int.parse(time)),
          await file.length(),
        ),
      );
    }
    return found..sort((a, b) => b.at.compareTo(a.at));
  }

  /// Makes one when the last is old enough.
  Future<void> makeIfDue() async {
    final every = ref.read(preferencesProvider).get(Settings.autoBackup).every;
    if (every == null) return;
    try {
      final last = (await future).firstOrNull?.at;
      if (last != null && DateTime.now().difference(last) < every) return;
      await (_making ??= make().whenComplete(() => _making = null));
    } on Object catch (error) {
      debugPrint('No backup was made: $error');
    }
  }

  Future<void> make({bool beforeRestore = false}) async {
    final text = await ref.read(backupServiceProvider).create();
    final folder = await ref.read(backupFolderProvider)();
    await folder.create(recursive: true);
    final time = DateTime.now().millisecondsSinceEpoch;
    final path = '${folder.path}/$time${beforeRestore ? '-before' : ''}.json';
    // Renamed at the end, so that half a file is never taken for a backup.
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
    ref.invalidateSelf();
    for (final old in (await future).skip(most)) {
      await old._file.delete();
    }
    ref.invalidateSelf();
  }

  Future<Uint8List> read(KeptBackup backup) => backup._file.readAsBytes();

  Future<void> remove(KeptBackup backup) async {
    await backup._file.delete();
    ref.invalidateSelf();
  }
}
