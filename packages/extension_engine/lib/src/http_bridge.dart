import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'cookie_jar.dart';
import 'host_policy.dart';

/// Performs HTTP requests on behalf of an extension.
///
/// Extensions never get a socket of their own, so this is the single place
/// where the host allowlist, size limit, timeout and request pacing apply.
class HttpBridge {
  HttpBridge({
    required this.client,
    required this.policy,
    this.minInterval = Duration.zero,
    this.timeout = const Duration(seconds: 20),
    this.maxBodyBytes = 10 * 1024 * 1024,
  });

  static const _maxRedirects = 5;
  static const _userAgent = 'Hoshi/0.1';

  final http.Client client;
  final HostPolicy policy;
  final Duration minInterval;
  final Duration timeout;
  final int maxBodyBytes;

  final _cookies = CookieJar();
  DateTime _nextSlot = DateTime.fromMillisecondsSinceEpoch(0);

  Future<Map<String, Object?>> send({
    required String method,
    required String url,
    Map<String, String> headers = const {},
    String? body,
  }) async {
    var uri = Uri.parse(url);
    var currentMethod = method.toUpperCase();
    var currentBody = body;
    final currentHeaders = {
      'user-agent': _userAgent,
      for (final MapEntry(:key, :value) in headers.entries)
        key.toLowerCase(): value,
    };

    // Redirects are followed by hand so that each hop is checked too.
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!policy.allows(uri)) {
        throw HttpBridgeException(
          'This extension is not allowed to contact '
          '${uri.host.isEmpty ? uri : uri.host}.',
        );
      }
      await _waitForSlot();

      final request = http.Request(currentMethod, uri)
        ..followRedirects = false
        ..headers.addAll(currentHeaders);
      final cookies = [
        ?currentHeaders['cookie'],
        ?_cookies.headerFor(uri),
      ].join('; ');
      if (cookies.isNotEmpty) request.headers['cookie'] = cookies;
      if (currentBody != null) {
        // Bytes, so that `http` does not rewrite the content type.
        request.bodyBytes = utf8.encode(currentBody);
      }

      final http.StreamedResponse response;
      final List<int> bytes;
      try {
        response = await client.send(request).timeout(timeout);
        bytes = await _read(response).timeout(timeout);
      } on TimeoutException {
        throw HttpBridgeException('${uri.host} took too long to respond.');
      } on http.ClientException {
        throw HttpBridgeException(
          'Could not reach ${uri.host}. Check your connection.',
        );
      }

      _cookies.save(uri, response.headersSplitValues['set-cookie'] ?? const []);
      final location = response.headers['location'];
      if (_isRedirect(response.statusCode) && location != null) {
        final next = uri.resolve(location);
        if (next.host != uri.host) {
          currentHeaders
            ..remove('authorization')
            ..remove('cookie');
        }
        final keepsMethod =
            response.statusCode == 307 || response.statusCode == 308;
        if (!keepsMethod && currentMethod != 'HEAD') {
          currentMethod = 'GET';
          currentBody = null;
          currentHeaders.remove('content-type');
        }
        uri = next;
        continue;
      }

      return {
        'status': response.statusCode,
        'url': uri.toString(),
        'headers': response.headers,
        'body': _decode(bytes, response.headers['content-type']),
      };
    }
    throw HttpBridgeException('${uri.host} redirected too many times.');
  }

  /// Reserves the next free slot, so concurrent calls queue up behind it.
  Future<void> _waitForSlot() async {
    final now = DateTime.now();
    final slot = _nextSlot.isAfter(now) ? _nextSlot : now;
    _nextSlot = slot.add(minInterval);
    final wait = slot.difference(now);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
  }

  Future<List<int>> _read(http.StreamedResponse response) async {
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      if (bytes.length > maxBodyBytes) {
        throw HttpBridgeException('The page is too large to read.');
      }
    }
    return bytes;
  }

  static bool _isRedirect(int status) =>
      const {301, 302, 303, 307, 308}.contains(status);

  static String _decode(List<int> bytes, String? contentType) {
    final charset = RegExp(
      r'charset="?([\w-]+)',
      caseSensitive: false,
    ).firstMatch(contentType ?? '')?.group(1);
    final encoding = Encoding.getByName(charset) ?? utf8;
    return encoding == utf8
        ? utf8.decode(bytes, allowMalformed: true)
        : encoding.decode(bytes);
  }
}

class HttpBridgeException implements Exception {
  HttpBridgeException(this.message);

  final String message;

  @override
  String toString() => message;
}
