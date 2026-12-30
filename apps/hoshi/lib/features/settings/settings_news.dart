import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database.dart' show DownloadState;
import '../../core/downloads/downloads.dart';
import '../../core/updates/updates.dart';

/// What there is to see behind the settings: downloads and a new version of
/// the app. The dock and the settings page mark it.
@immutable
class SettingsNews {
  const SettingsNews({
    this.version,
    this.updateStep = 'is available',
    this.left = 0,
    this.paused = 0,
    this.failed = 0,
    this.busy = false,
    this.percent,
  });

  /// The new version of the app.
  final String? version;

  /// How far it is on its way to this device.
  final String updateStep;

  /// Episodes and chapters that are not here yet, without those that failed or
  /// were paused.
  final int left;

  /// Those that somebody paused. They are named and not marked: nothing happens
  /// to them until that person wants it.
  final int paused;
  final int failed;

  /// Whether something is being downloaded right now.
  final bool busy;

  /// How far all of the downloads are, or null while that is not known. Whole
  /// numbers, because nobody sees less and every change draws the dock again.
  final int? percent;

  double? get progress => percent == null ? null : percent! / 100;

  /// What somebody can do something about. Downloads that go on by themselves
  /// have a ring instead.
  int get count => (version == null ? 0 : 1) + failed;

  String? get downloads => left + failed == 0
      ? null
      : [
          if (left > 0)
            busy
                ? percent == null
                      ? 'Downloading $left'
                      : 'Downloading $left, $percent%'
                : '$left waiting',
          if (failed > 0) '$failed failed',
        ].join(', ');

  /// What to say about downloads where there is nothing to mark.
  String? get resting => paused == 0 ? null : '$paused paused';

  String? get update => version == null ? null : '$version $updateStep';

  String? get words {
    final all = [?update, ?downloads];
    return all.isEmpty ? null : all.join(', ');
  }

  @override
  bool operator ==(Object other) =>
      other is SettingsNews &&
      other.version == version &&
      other.updateStep == updateStep &&
      other.left == left &&
      other.paused == paused &&
      other.failed == failed &&
      other.busy == busy &&
      other.percent == percent;

  @override
  int get hashCode =>
      Object.hash(version, updateStep, left, paused, failed, busy, percent);
}

final settingsNewsProvider = Provider<SettingsNews>((ref) {
  final rows = [
    for (final item
        in ref.watch(downloadsProvider).value ?? const <DownloadItem>[])
      if (item.row.state != DownloadState.done) item,
  ];
  int count(DownloadState state) =>
      rows.where((item) => item.row.state == state).length;
  final failed = count(DownloadState.failed);
  final paused = count(DownloadState.paused);
  final running = [
    for (final item in rows)
      if (item.row.state == DownloadState.running) item,
  ];
  final install = ref.watch(installProvider);
  final known = [for (final item in running) ?item.progress];
  return SettingsNews(
    version:
        ref.watch(newReleaseProvider)?.version.toString() ??
        (install is InstallReady ? '${install.version}' : null),
    updateStep: switch (install) {
      InstallIdle() => 'is available',
      InstallDownloading(:final progress) =>
        'is ${(progress * 100).floor()}% here',
      InstallReady() => 'can be installed',
    },
    left: rows.length - failed - paused,
    paused: paused,
    failed: failed,
    busy: running.isNotEmpty,
    percent: known.isEmpty || known.length < running.length
        ? null
        : (known.reduce((a, b) => a + b) / known.length * 100).floor(),
  );
});
