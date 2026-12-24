import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

import '../providers.dart';
import 'release.dart';
import 'update_service.dart';

/// The version that is running.
final appVersionProvider = FutureProvider<Version>(
  (ref) async => Version.parse((await PackageInfo.fromPlatform()).version),
);

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(ref.watch(httpClientProvider)),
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

/// Lives as long as the app, so a download goes on when its sheet is closed.
final installProvider = NotifierProvider<InstallNotifier, InstallState>(
  InstallNotifier.new,
);

class InstallNotifier extends Notifier<InstallState> {
  @override
  InstallState build() => const InstallIdle();

  Future<void> start(Release release) async {
    if (state is InstallDownloading) return;
    state = const InstallDownloading(0);
    final service = ref.read(updateServiceProvider);
    try {
      var shown = 0.0;
      final file = await service.download(release, (progress) {
        if (progress < 1 && progress - shown < .01) return;
        shown = progress;
        state = InstallDownloading(progress);
      });
      await service.install(file);
      state = const InstallIdle();
    } on UpdateException catch (error) {
      state = InstallIdle(error.message);
    }
  }
}
