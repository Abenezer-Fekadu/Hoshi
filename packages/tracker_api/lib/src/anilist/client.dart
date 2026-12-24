import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:source_api/json.dart';

import '../exceptions.dart';

/// Sends GraphQL requests and turns everything that can go wrong into a
/// [TrackerException].
class AniListClient {
  AniListClient(this._http, this._endpoint);

  static const _timeout = Duration(seconds: 20);

  final http.Client _http;
  final Uri _endpoint;

  /// AniList blocks apps that keep asking after being told to wait.
  final _waiting = Stopwatch();
  var _wait = Duration.zero;

  Future<T> run<T>(
    String query,
    Map<String, Object?> variables,
    T Function(Json data) parse, {
    String? token,
  }) async {
    if (_waiting.isRunning && _waiting.elapsed < _wait) throw _busy;
    _waiting.stop();

    final http.Response response;
    try {
      response = await _http
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'query': query, 'variables': variables}),
          )
          .timeout(_timeout);
    } on Exception catch (error) {
      throw TrackerException(
        'AniList could not be reached. Check your connection.',
        temporary: true,
        cause: error,
      );
    }

    if (response.statusCode == 429) {
      final seconds = int.tryParse(response.headers['retry-after'] ?? '') ?? 60;
      _wait = Duration(seconds: seconds.clamp(1, 300));
      _waiting
        ..reset()
        ..start();
      throw _busy;
    }

    try {
      final body = asJson(
        jsonDecode(utf8.decode(response.bodyBytes)),
        'response',
      );
      final errors = body.list('errors');
      if (errors.isNotEmpty) {
        throw _failure(response.statusCode, asJson(errors.first, 'error'));
      }
      return parse(asJson(body['data'], 'data'));
    } on FormatException catch (error) {
      throw TrackerException(
        response.statusCode >= 500
            ? 'AniList is not working right now. Try again later.'
            : 'AniList sent something Hoshi does not understand.',
        cause: 'HTTP ${response.statusCode}: ${error.message}',
        temporary: response.statusCode >= 500,
      );
    }
  }

  TrackerException get _busy {
    final left = (_wait - _waiting.elapsed).inSeconds + 1;
    return TrackerException(
      'AniList needs a short break. Try again in $left seconds.',
      temporary: true,
    );
  }

  TrackerException _failure(int status, Json error) {
    final message = '${error['message']}';
    if (status == 401 || message.toLowerCase().contains('invalid token')) {
      return TrackerException(
        'Your AniList sign-in has ended. Sign in again.',
        cause: message,
        signedOut: true,
      );
    }
    return TrackerException(
      switch (status) {
        404 => 'AniList does not have this title.',
        403 || >= 500 => 'AniList is not working right now. Try again later.',
        _ => 'AniList did not accept this: $message',
      },
      cause: 'HTTP $status: $message',
      temporary: status == 403 || status >= 500,
    );
  }
}
