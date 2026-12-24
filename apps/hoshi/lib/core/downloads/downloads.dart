import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';
import '../library_repository.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../sources/source_providers.dart';
import 'download_service.dart';

export 'download_service.dart' show DownloadItem, DownloadKeys, byNumber;

final downloadFolderProvider = Provider<Future<Directory> Function()>(
  (ref) =>
      () async => Directory(
        '${(await getApplicationSupportDirectory()).path}/downloads',
      ),
);

/// Computers are rarely on mobile data and cannot always tell: on Linux without
/// NetworkManager the question is never answered.
final knowsMobileData = Platform.isAndroid || Platform.isIOS;

/// Whether the connection is one that may be used for large files.
final networkCheckProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    if (!knowsMobileData ||
        !ref.read(preferencesProvider).get(Settings.wifiOnly)) {
      return true;
    }
    try {
      final found = await Connectivity().checkConnectivity();
      return !found.contains(ConnectivityResult.mobile) ||
          found.contains(ConnectivityResult.wifi) ||
          found.contains(ConnectivityResult.ethernet);
    } on Object {
      return true;
    }
  },
);

final downloadServiceProvider = Provider<DownloadService>((ref) {
  final service = DownloadService(
    db: ref.watch(databaseProvider),
    library: ref.watch(libraryRepositoryProvider),
    client: ref.watch(httpClientProvider),
    sourceOf: (id) => ref.read(sourceProvider(id).future),
    root: ref.watch(downloadFolderProvider),
    preferences: () => ref.read(preferencesProvider),
    mayUseNetwork: ref.watch(networkCheckProvider),
  );
  for (final setting in <Setting>[Settings.atOnce, Settings.wifiOnly]) {
    ref.listen(
      preferencesProvider.select((p) => p.get(setting)),
      (_, _) => service.fill().ignore(),
    );
  }
  ref.onDispose(() => service.close().ignore());
  return service;
});

/// Goes on with the queue whenever the connection changes. Watched by the
/// app's frame.
final downloadResumerProvider = Provider<void>((ref) {
  final service = ref.watch(downloadServiceProvider);
  service.resumeAfterRestart().ignore();
  if (!knowsMobileData) return;
  final changes = Connectivity().onConnectivityChanged.listen(
    (_) => service.fill().ignore(),
    onError: (Object error) => debugPrint('Connection unknown: $error'),
  );
  ref.onDispose(() => changes.cancel().ignore());
});

final downloadsProvider = StreamProvider<List<DownloadItem>>(
  (ref) => ref.watch(downloadServiceProvider).watchAll(),
);

final titleDownloadsProvider = StreamProvider.autoDispose
    .family<Map<String, Download>, TitleKey>(
      (ref, key) => ref.watch(downloadServiceProvider).watchTitle(key),
    );
