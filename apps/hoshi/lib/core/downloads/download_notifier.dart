import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database.dart';
import '../preferences/preferences.dart';
import '../releases/notifications.dart';
import 'downloads.dart';

/// Shows downloads among the notifications of the system. Watched by the
/// app's frame.
final downloadNotifierProvider = Provider<void>((ref) {
  final notifier = DownloadNotifier(
    ref.watch(notificationsProvider),
    () => ref.read(preferencesProvider),
    ask: () async {
      // Once. Whoever says no is not asked again with every download.
      final preferences = ref.read(preferencesProvider);
      if (preferences.get(Settings.askedForDownloads)) return;
      await ref
          .read(preferencesProvider.notifier)
          .set(Settings.askedForDownloads, true);
      await ref.read(notificationsProvider).ask();
    },
  );
  ref
    ..listen(downloadsProvider, (_, now) {
      if (now.value case final items?) notifier.update(items);
    }, fireImmediately: true)
    ..listen(
      preferencesProvider.select((p) => p.get(Settings.notifyDownloads)),
      (_, _) => notifier.update(ref.read(downloadsProvider).value ?? const []),
    )
    ..onDispose(notifier.close);
});

class DownloadNotifier {
  DownloadNotifier(
    this._notifications,
    this._preferences, {
    this.ask,
    this.pace = const Duration(seconds: 1),
  });

  /// Computers have no place for a notification that keeps changing.
  static final showsProgress = Platform.isAndroid;

  final Notifications _notifications;
  final AppPreferences Function() _preferences;
  final Future<void> Function()? ask;

  /// Android drops updates that come faster.
  final Duration pace;

  Timer? _timer;
  List<DownloadItem> _items = const [];

  /// How each one was, to tell what has changed since. Null at first: what was
  /// finished before the app opened is no news.
  Map<(String, String, String), DownloadState>? _states;

  /// What ended since the queue was last empty.
  final _done = <DownloadItem>[];
  final _failed = <DownloadItem>[];
  var _shown = false;

  static (String, String, String) _idOf(DownloadItem item) =>
      (item.row.sourceId, item.row.entryId, item.row.unitId);

  void update(List<DownloadItem> items) {
    _items = items;
    final before = _states;
    _states = {for (final item in items) _idOf(item): item.row.state};
    if (before != null) {
      for (final item in items) {
        final last = before[_idOf(item)];
        final now = item.row.state;
        if (last == now || last == null) continue;
        if (now == DownloadState.done) _done.add(item);
        if (now == DownloadState.failed) _failed.add(item);
      }
    }
    _timer ??= Timer(pace, () {
      _timer = null;
      _show().catchError(
        (Object error) => debugPrint('Downloads are not shown: $error'),
      );
    });
  }

  Future<void> _show() async {
    final running = [
      for (final item in _items)
        if (item.row.state == DownloadState.running) item,
    ];
    final waiting = _items
        .where((item) => item.row.state == DownloadState.waiting)
        .length;
    final preferences = _preferences();
    if (running.isNotEmpty) {
      if (!showsProgress || !preferences.get(Settings.notifyDownloads)) {
        if (_shown) await _notifications.showDownload(null);
        _shown = false;
        return;
      }
      await ask?.call();
      _shown = true;
      await _notifications.showDownload(describe(running, waiting));
      return;
    }
    if (_shown) await _notifications.showDownload(null);
    _shown = false;
    // Only once nothing is left, or a season would be twelve notifications.
    if (waiting > 0 || (_done.isEmpty && _failed.isEmpty)) return;
    final done = [..._done], failed = [..._failed];
    _done.clear();
    _failed.clear();
    if (preferences.get(Settings.notifyDownloadsEnd)) {
      await _notifications.showDownloadsEnded(
        done.length,
        failed.length,
        [
          if (done.isNotEmpty) namesOf(done),
          if (failed.isNotEmpty)
            done.isEmpty ? namesOf(failed) : 'Failed: ${namesOf(failed)}',
        ].join('\n'),
      );
    }
  }

  /// "Copperwing, Episode 3" at 40 %, "2 more waiting".
  static DownloadStatus describe(List<DownloadItem> running, int waiting) {
    final known = [for (final item in running) ?item.progress];
    final more = running.length - 1 + waiting;
    return DownloadStatus(
      title: 'Downloading ${running.first.title.name}',
      text: [
        running.first.row.unitTitle,
        if (more > 0) '$more more',
      ].join(', '),
      progress: known.length == running.length
          ? known.reduce((a, b) => a + b) / known.length
          : null,
    );
  }

  /// "Copperwing: Episode 3, Episode 4", a line for each title.
  @visibleForTesting
  static String namesOf(List<DownloadItem> items) {
    const most = 4;
    final units = <String, List<String>>{};
    for (final item in items) {
      units.putIfAbsent(item.title.name, () => []).add(item.row.unitTitle);
    }
    return [
      for (final MapEntry(key: title, value: names) in units.entries)
        '$title: ${[...names.take(names.length > most + 1 ? most : names.length), if (names.length > most + 1) '${names.length - most} more'].join(', ')}',
    ].join('\n');
  }

  void close() => _timer?.cancel();
}
