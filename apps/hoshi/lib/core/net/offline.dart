import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../preferences/preferences.dart';

enum Offline {
  no,

  /// The person wants it.
  chosen,

  /// There is no connection.
  forced;

  bool get isOn => this != no;
}

const offlineMessage = 'You are offline. What you downloaded still opens.';

/// Refuses requests while Hoshi is offline, so that nothing waits for an
/// answer that cannot come.
class OfflineGuard extends http.BaseClient {
  OfflineGuard(this._inner);

  /// For all of them. Set by [offlineProvider].
  static var isUp = false;

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      isUp ? throw OfflineException(request.url) : _inner.send(request);

  @override
  void close() => _inner.close();
}

class OfflineException extends http.ClientException {
  OfflineException([Uri? uri]) : super(offlineMessage, uri);
}

/// Whether the device has any connection. Only phones can tell for sure.
final connectionProvider = StreamProvider<bool>((ref) async* {
  if (!Platform.isAndroid && !Platform.isIOS) {
    yield true;
    return;
  }
  bool has(List<ConnectivityResult> found) =>
      found.any((kind) => kind != ConnectivityResult.none);
  try {
    yield has(await Connectivity().checkConnectivity());
    yield* Connectivity().onConnectivityChanged.map(has);
  } on Object catch (error) {
    debugPrint('Connection unknown: $error');
    yield true;
  }
});

final offlineProvider = Provider<Offline>((ref) {
  final (chosen, alone) = ref.watch(
    preferencesProvider.select(
      (p) => (p.get(Settings.offline), p.get(Settings.offlineAlone)),
    ),
  );
  final state = chosen
      ? Offline.chosen
      : alone && ref.watch(connectionProvider).value == false
      ? Offline.forced
      : Offline.no;
  OfflineGuard.isUp = state.isOn;
  return state;
});
