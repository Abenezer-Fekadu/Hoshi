import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

import '../net/names.dart';

/// Pictures that were loaded, kept on this device for a while.
///
/// Pages have a queue of their own: covers of a slow site should not hold up
/// reading on another one.
///
/// How much they may hold is up to the person; see `Caches.trim`. The package
/// itself only counts files, which says little about their size.
final coverStore = _store('covers');
final pageStore = _store('pages', arriving: pagesArriving);

/// How much of the pages that load right now is there.
final pagesArriving = Arriving();

/// How much of a picture has arrived, and how much there is, if its site says.
typedef Arrived = ({int bytes, int? of});

/// Tells what is on its way. Only of pictures that have begun to arrive.
class Arriving extends ChangeNotifier {
  final _now = <Uri, Arrived>{};

  Arrived? operator [](Uri url) => _now[url];

  void report(Uri url, Arrived now) {
    final before = _now[url];
    _now[url] = now;
    // A page comes in hundreds of pieces. Nobody sees more than whole percents.
    if (before == null || _step(before) != _step(now)) notifyListeners();
  }

  static int _step(Arrived now) =>
      now.of == null ? now.bytes ~/ 65536 : now.bytes * 100 ~/ now.of!;

  void end(Uri url) {
    if (_now.remove(url) != null) notifyListeners();
  }
}

CacheManager _store(String name, {Arriving? arriving}) => CacheManager(
  Config(
    name,
    maxNrOfCacheObjects: 100000,
    stalePeriod: const Duration(days: 3650),
    fileService: HttpFileService(
      httpClient: PatientClient(newClient(), arriving: arriving),
    ),
  ),
);

/// Gives up on a picture that stops arriving, and asks again.
///
/// Without that, a request that is never answered would keep its place in the
/// queue for good.
class PatientClient extends http.BaseClient {
  PatientClient(
    this._inner, {
    this.patience = const Duration(seconds: 15),
    this.arriving,
  });

  static const _attempts = 3;

  final http.Client _inner;

  /// How long nothing at all may arrive.
  final Duration patience;

  /// Told how far each one is.
  final Arriving? arriving;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await _inner
            .send(
              http.Request(request.method, request.url)
                ..headers.addAll(request.headers),
            )
            .timeout(patience);
        final bytes = BytesBuilder(copy: false);
        final length = response.contentLength;
        final whole = length == null || length <= 0 ? null : length;
        await response.stream.timeout(patience).forEach((part) {
          bytes.add(part);
          arriving?.report(request.url, (
            bytes: bytes.length,
            // Some count what they sent packed.
            of: whole == null || bytes.length > whole ? null : whole,
          ));
        });
        return http.StreamedResponse(
          Stream.value(bytes.takeBytes()),
          response.statusCode,
          contentLength: response.contentLength,
          request: request,
          headers: response.headers,
          reasonPhrase: response.reasonPhrase,
        );
      } on TimeoutException {
        if (attempt == _attempts) {
          throw http.ClientException('No answer', request.url);
        }
      } on http.ClientException {
        if (attempt == _attempts) rethrow;
      } finally {
        arriving?.end(request.url);
      }
    }
  }

  @override
  void close() => _inner.close();
}
