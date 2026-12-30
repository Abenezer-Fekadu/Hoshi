import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

import '../preferences/preferences.dart';
import '../providers.dart';
import '../releases/notifications.dart';
import 'release.dart';
import 'update_service.dart';

/// The version that is running.
final appVersionProvider = FutureProvider<Version>(
  (ref) async => Version.parse((await PackageInfo.fromPlatform()).version),
);

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(
    ref.watch(httpClientProvider),
    folder: ref.watch(updatesFolderProvider),
    formerFolder: UpdateService.folderUntil016,
  ),
);

/// Where new versions are kept until they are installed. Replaced in tests.
final updatesFolderProvider = Provider<Future<Directory> Function()>(
  (ref) => UpdateService.defaultFolder,
);

/// Whether the app can install a new version itself. Elsewhere it opens the
/// download page.
final canInstallProvider = Provider<bool>((ref) => Platform.isAndroid);

/// What is known about published versions.
typedef UpdateCheck = ({
  /// Newest first. Null before the first check that worked.
  List<Release>? releases,
  bool checking,
  String? error,
});

/// Nothing is asked before the first [UpdateCheckNotifier.check].
final updateCheckProvider = NotifierProvider<UpdateCheckNotifier, UpdateCheck>(
  UpdateCheckNotifier.new,
);

class UpdateCheckNotifier extends Notifier<UpdateCheck> {
  static const _fresh = Duration(hours: 6);

  DateTime? _checkedAt;
  Future<void>? _running;

  @override
  UpdateCheck build() => (releases: null, checking: false, error: null);

  /// Asks GitHub, unless [onlyIfOld] and the last answer is recent. Failing
  /// keeps what was known.
  Future<void> check({bool onlyIfOld = false}) async {
    final checkedAt = _checkedAt;
    if (onlyIfOld &&
        checkedAt != null &&
        DateTime.now().difference(checkedAt) < _fresh) {
      return;
    }
    await (_running ??= _check().whenComplete(() => _running = null));
  }

  Future<void> _check() async {
    state = (releases: state.releases, checking: true, error: null);
    try {
      final releases = await ref.read(updateServiceProvider).releases();
      _checkedAt = DateTime.now();
      state = (releases: releases, checking: false, error: null);
    } on UpdateException catch (error) {
      state = (releases: state.releases, checking: false, error: error.message);
    }
  }
}

/// The newest version, if it is newer than this one.
final newReleaseProvider = Provider<Release?>((ref) {
  final version = ref.watch(appVersionProvider).value;
  final newest = ref.watch(
    updateCheckProvider.select((check) => check.releases?.firstOrNull),
  );
  if (version == null || newest == null) return null;
  return newest.version > version ? newest : null;
});

sealed class InstallState {
  const InstallState();
}

class InstallIdle extends InstallState {
  const InstallIdle([this.error]);

  final String? error;
}

class InstallDownloading extends InstallState {
  const InstallDownloading(this.progress);

  final double progress;
}

/// It is on this device and can be installed at any time.
class InstallReady extends InstallState {
  const InstallReady(this.version, this.file, [this.error]);

  final Version version;
  final File file;
  final String? error;
}

/// Lives as long as the app, so a download goes on when its sheet is closed.
final installProvider = NotifierProvider<InstallNotifier, InstallState>(
  InstallNotifier.new,
);

class InstallNotifier extends Notifier<InstallState> {
  Completer<void>? _stop;
  Future<void>? _running;
  Future<void> _looked = Future.value();

  UpdateService get _service => ref.read(updateServiceProvider);

  @override
  InstallState build() {
    if (ref.watch(canInstallProvider)) _looked = _look();
    return const InstallIdle();
  }

  /// Finds what was downloaded before the app was closed.
  Future<void> _look() async {
    try {
      final installed = await ref.read(appVersionProvider.future);
      final found = await _service.downloaded(installed);
      if (!ref.mounted || state is! InstallIdle) return;
      if (found == null) return await _tell(null);
      state = InstallReady(found.version, found.file);
    } on Object catch (error) {
      debugPrint('Downloaded updates were not looked for: $error');
    }
  }

  /// Downloads [release], or installs it if that was done.
  Future<void> start(Release release) async {
    await _looked;
    if (state is InstallDownloading) return;
    if (state case InstallReady(:final version)
        when version == release.version) {
      return install();
    }
    await (_running = _download(release));
  }

  Future<void> _download(Release release) async {
    final stop = _stop = Completer<void>();
    final version = '${release.version}';
    state = const InstallDownloading(0);
    // Nobody has to answer before it starts.
    unawaited(_askOnce());
    try {
      var shown = -1.0;
      final sinceTold = Stopwatch();
      final file = await _service.download(release, stop: stop.future, (
        progress,
      ) {
        if (stop.isCompleted) return;
        if (progress < 1 && progress - shown < .01) return;
        shown = progress;
        state = InstallDownloading(progress);
        // Android drops updates that come faster.
        if (sinceTold.isRunning && sinceTold.elapsedMilliseconds < 1000) return;
        sinceTold
          ..reset()
          ..start();
        _tell(UpdateLoading(version, progress)).ignore();
      });
      state = InstallReady(release.version, file);
      await _tell(UpdateWaiting(version));
      // Android does not let an app open anything from behind another one.
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await install();
      }
    } on UpdateStopped {
      state = const InstallIdle();
      await _tell(null);
    } on UpdateException catch (error) {
      state = InstallIdle(error.message);
      await _tell(UpdateFailed(version, error.message));
    }
  }

  /// Opens the installer of the system with what was downloaded.
  Future<void> install() async {
    await _looked;
    if (state case InstallReady(:final version, :final file)) {
      try {
        if (!file.existsSync()) {
          state = const InstallIdle('The download is gone. Please try again.');
          return await _tell(null);
        }
        await _service.install(file);
        state = InstallReady(version, file);
      } on UpdateException catch (error) {
        state = InstallReady(version, file, error.message);
      }
    }
  }

  /// Stops the download. What is there stays, and the next one goes on from it.
  Future<void> stop() async {
    if (_stop case final stop? when !stop.isCompleted) stop.complete();
    await _running;
  }

  /// Deletes what was downloaded.
  Future<void> remove() async {
    await stop();
    await _service.clear();
    state = const InstallIdle();
    await _tell(null);
  }

  /// Whoever says no is not asked again with every download.
  Future<void> _askOnce() async {
    try {
      if (ref.read(preferencesProvider).get(Settings.askedForDownloads)) return;
      await ref
          .read(preferencesProvider.notifier)
          .set(Settings.askedForDownloads, true);
      await ref.read(notificationsProvider).ask();
    } on Object catch (error) {
      debugPrint('Notifications were not asked for: $error');
    }
  }

  /// Updating works without notifications as well.
  Future<void> _tell(UpdateNote? note) async {
    if (!ref.read(canInstallProvider)) return;
    try {
      await ref.read(notificationsProvider).showUpdate(note);
    } on Object catch (error) {
      debugPrint('The update is not shown: $error');
    }
  }
}
