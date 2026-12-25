import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

import '../net/names.dart';

/// Pictures that were loaded, kept on this device for a while.
///
/// Pages have a queue of their own: covers of a slow site should not hold up
/// reading on another one.
final coverStore = _store('covers', 1000);
final pageStore = _store('pages', 600);

CacheManager _store(String name, int most) => CacheManager(
  Config(
    name,
    maxNrOfCacheObjects: most,
    stalePeriod: const Duration(days: 30),
    fileService: HttpFileService(httpClient: PatientClient(newClient())),
  ),
);

/// Gives up on a picture that stops arriving, and asks again.
///
/// Without that, a request that is never answered would keep its place in the
/// queue for good.
class PatientClient extends http.BaseClient {
  PatientClient(this._inner, {this.patience = const Duration(seconds: 15)});

  static const _attempts = 3;

  final http.Client _inner;

  /// How long nothing at all may arrive.
  final Duration patience;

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
        await response.stream.timeout(patience).forEach(bytes.add);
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
      }
    }
  }

  @override
  void close() => _inner.close();
}
