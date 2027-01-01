import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences/preferences.dart';

/// Computers are rarely on mobile data and cannot always tell: on Linux without
/// NetworkManager the question is never answered.
final knowsMobileData = Platform.isAndroid || Platform.isIOS;

bool isMobileData(List<ConnectivityResult> found) =>
    found.contains(ConnectivityResult.mobile) &&
    !found.contains(ConnectivityResult.wifi) &&
    !found.contains(ConnectivityResult.ethernet);

final mobileDataProvider = StreamProvider<bool>((ref) async* {
  if (!knowsMobileData) {
    yield false;
    return;
  }
  try {
    yield isMobileData(await Connectivity().checkConnectivity());
    yield* Connectivity().onConnectivityChanged.map(isMobileData);
  } on Object catch (error) {
    debugPrint('Connection unknown: $error');
    yield false;
  }
});

/// Whether to load less right now: smaller covers, no wide pictures, videos in
/// 480p to begin with, and only the next page of a chapter.
final savesDataProvider = Provider<bool>((ref) {
  final wish = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.dataSaver)),
  );
  return Thrift.isOn = switch (wish) {
    DataSaver.off => false,
    DataSaver.always => true,
    DataSaver.mobile => ref.watch(mobileDataProvider).value ?? false,
  };
});

/// The same for what has no `ref`. Set by [savesDataProvider].
abstract final class Thrift {
  static var isOn = false;

  /// The smaller version of a cover, at the two sites known to have one.
  static Uri? lighter(Uri picture) {
    final path = picture.path;
    final smaller = switch (picture.host) {
      's4.anilist.co' when path.contains('/large/') => path.replaceFirst(
        '/large/',
        '/medium/',
      ),
      'cdn.myanimelist.net' when path.endsWith('l.jpg') =>
        '${path.substring(0, path.length - 5)}.jpg',
      _ => null,
    };
    return smaller == null ? null : picture.replace(path: smaller);
  }
}
