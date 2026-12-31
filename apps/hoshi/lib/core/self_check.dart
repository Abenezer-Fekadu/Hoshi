import 'dart:async';
import 'dart:io';

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:source_api/source_api.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'database/database.dart';
import 'tracking/accounts.dart';
import 'tracking/linux_secrets.dart';

/// Tries the parts of the app that differ between systems and writes the
/// results to a file. The machines that build Hoshi use it, because nobody
/// sits in front of them: `HOSHI_CHECK` is the file to write, and
/// `HOSHI_CHECK_VIDEO` a video to play. Does nothing for anyone else.
Future<void> checkIfAsked(AppDatabase database) async {
  final target = Platform.environment['HOSHI_CHECK'];
  if (target == null || target.isEmpty) return;
  final lines = <String>['system: ${Platform.operatingSystemVersion}'];
  var failed = false;

  Future<void> attempt(String name, Future<String> Function() run) async {
    try {
      lines.add('$name: ${await run().timeout(const Duration(seconds: 25))}');
    } on Object catch (error) {
      lines.add('$name: FAILED, $error');
      failed = true;
    }
  }

  await attempt('extensions', _extension);
  await attempt('database', () async {
    final row = await database
        .customSelect('SELECT sqlite_version() AS version')
        .getSingle();
    return 'SQLite ${row.read<String>('version')}';
  });
  await attempt('sign-ins', () async {
    final store = newSecretStore();
    await store.write('hoshi.check', 'kept');
    final found = await store.read('hoshi.check');
    await store.write('hoshi.check', null);
    if (found != 'kept') throw StateError('it came back as $found');
    if (!Platform.isLinux) return 'kept safely';
    final keyring = await LinuxSecretStore.isKeyringThere();
    return 'kept safely ${keyring ? 'in the keyring' : 'in a private file'}';
  });
  if (Platform.environment['HOSHI_CHECK_VIDEO'] case final video?) {
    await attempt('video', () => _play(File(video)));
  }
  lines.add(failed ? 'done: something is broken' : 'done: everything works');
  await File(target).writeAsString('${lines.join('\n')}\n');
  debugPrint(lines.join('\n'));
}

Future<String> _extension() async {
  final source = JsMediaSource.load(
    manifest: SourceManifest.fromJson({
      'id': 'check',
      'name': 'Check',
      'version': 1,
      'apiVersion': sourceApiVersion,
      'language': 'en',
      'types': ['manga'],
      'hosts': <String>[],
    }),
    script: '''
      registerSource({
        async browse() {
          const id = [1, 2, 3].map((n) => n * 2).join('-');
          return { entries: [{ id, type: 'manga', title: 'Yes' }], hasNextPage: false };
        },
        async search() { return { entries: [], hasNextPage: false }; },
        async details() { return null; },
        async pages() { return []; },
      });
    ''',
  );
  try {
    final page = await source.browse(SourceListing.popular, MediaType.manga, 1);
    final id = page.entries.single.id;
    if (id != '2-4-6') throw StateError('it answered $id');
    return 'they start and answer';
  } finally {
    source.dispose();
  }
}

/// Plays the first seconds, through the engine that Lumen uses here.
Future<String> _play(File file) async {
  final engine = VideoPlayerPlatform.instance;
  await engine.init();
  final id = await engine.createWithOptions(
    VideoCreationOptions(
      dataSource: DataSource(
        sourceType: DataSourceType.file,
        uri: file.uri.toString(),
      ),
      viewType: VideoViewType.textureView,
    ),
  );
  if (id == null) throw StateError('no player');
  try {
    final ready = await engine
        .videoEventsFor(id)
        .firstWhere((e) => e.eventType == VideoEventType.initialized);
    await engine.setVolume(id, 0);
    await engine.play(id);
    for (var tries = 0; tries < 60; tries++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final at = await engine.getPosition(id);
      if (at > const Duration(seconds: 1)) {
        final size = ready.size;
        return '${size?.width.round()}×${size?.height.round()} plays';
      }
    }
    throw StateError('it stands still');
  } finally {
    await engine.dispose(id);
  }
}
