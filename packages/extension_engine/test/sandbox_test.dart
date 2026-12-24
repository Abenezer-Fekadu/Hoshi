import 'dart:async';
import 'dart:convert';

import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

SourceManifest manifestWith([Map<String, Object?> extra = const {}]) =>
    SourceManifest.fromJson({
      'id': 'test',
      'name': 'Test',
      'version': 1,
      'apiVersion': sourceApiVersion,
      'language': 'en',
      'types': ['manga'],
      'hosts': ['good.test', '*.cdn.test'],
      ...extra,
    });

/// A source whose `pages` runs [body]; the other functions do nothing.
JsMediaSource sourceRunning(
  String body, {
  Future<http.Response> Function(http.Request)? onRequest,
  void Function(String)? onLog,
}) {
  final source = JsMediaSource.load(
    manifest: manifestWith(),
    script:
        'registerSource({ async browse() {}, async search() {}, '
        'async details() {}, async pages({ id }) { $body } });',
    client: MockClient(onRequest ?? (_) async => http.Response('ok', 200)),
    onLog: onLog,
  );
  addTearDown(source.dispose);
  return source;
}

Matcher failsWith(String text) => throwsA(
  isA<SourceException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  group('network access', () {
    test('only allowed hosts can be contacted', () async {
      final seen = <String>[];
      final source = sourceRunning(
        'await http.get(id); return [];',
        onRequest: (request) async {
          seen.add(request.url.host);
          return http.Response('', 200);
        },
      );
      await source.pages('https://good.test/a');
      await source.pages('https://img.cdn.test/a');
      for (final url in [
        'https://evil.test/',
        'https://good.test.evil.test/',
        'https://evilcdn.test/',
        'https://good.test@evil.test/',
        'file:///etc/passwd',
      ]) {
        await expectLater(source.pages(url), failsWith('not allowed'));
      }
      expect(seen, ['good.test', 'img.cdn.test']);
    });

    test('redirects are checked and lose credentials on a new host', () async {
      final seen = <http.Request>[];
      final source = sourceRunning(
        'await http.get(id, { headers: { Authorization: "secret" } }); return [];',
        onRequest: (request) async {
          seen.add(request);
          return switch (request.url.path) {
            '/ok' => http.Response(
              '',
              302,
              headers: {'location': 'https://a.cdn.test/end'},
            ),
            '/bad' => http.Response(
              '',
              302,
              headers: {'location': 'https://evil.test/'},
            ),
            '/loop' => http.Response('', 302, headers: {'location': '/loop'}),
            _ => http.Response('', 200),
          };
        },
      );
      await source.pages('https://good.test/ok');
      expect(seen.first.headers['authorization'], 'secret');
      expect(seen.last.headers, isNot(contains('authorization')));
      await expectLater(
        source.pages('https://good.test/bad'),
        failsWith('not allowed'),
      );
      await expectLater(
        source.pages('https://good.test/loop'),
        failsWith('too many times'),
      );
    });

    test('forms, JSON and queries are encoded', () async {
      final seen = <http.Request>[];
      final source = sourceRunning(
        '''
        await http.post("https://good.test/", { form: { q: "a b&c" } });
        await http.post("https://good.test/", { json: { q: "é" } });
        await http.get("https://good.test/?x=1", { query: { q: "a&b", no: null } });
        return [];''',
        onRequest: (request) async {
          seen.add(request);
          return http.Response('', 200);
        },
      );
      await source.pages('');
      expect(seen[0].body, 'q=a%20b%26c');
      expect(jsonDecode(utf8.decode(seen[1].bodyBytes)), {'q': 'é'});
      expect(seen[1].headers['content-type'], 'application/json');
      expect(seen[2].url.queryParameters, {'x': '1', 'q': 'a&b'});
    });

    test('cookies go back only to the site that set them', () async {
      final seen = <String, String?>{};
      final source = sourceRunning(
        'await http.get(id); return [];',
        onRequest: (request) async {
          seen['${request.url.host}${request.url.path}'] =
              request.headers['cookie'];
          return http.Response(
            '',
            200,
            headers: request.url.path == '/login'
                ? {
                    'set-cookie':
                        'a=1; Path=/, b=2; Path=/shop; HttpOnly, '
                        'c=3; Domain=evil.test, old=1; Max-Age=0',
                  }
                : {},
          );
        },
      );
      for (final url in [
        'good.test/login',
        'good.test/',
        'good.test/shop/1',
        'img.cdn.test/',
      ]) {
        await source.pages('https://$url');
      }
      expect(seen, {
        'good.test/login': null,
        'good.test/': 'a=1',
        'good.test/shop/1': 'a=1; b=2',
        'img.cdn.test/': null,
      });
    });

    test('there is no way around the bridge', () async {
      final logs = <String>[];
      final source = sourceRunning('''
        log(typeof __host, typeof XMLHttpRequest, typeof WebSocket, typeof require);
        try { await fetch("https://evil.test/"); log("fetched"); } catch (e) { log("blocked"); }
        return [];''', onLog: logs.add);
      await source.pages('');
      expect(logs, ['undefined undefined undefined undefined', 'blocked']);
    });
  });

  group('misbehaving scripts', () {
    test('an endless loop is stopped and the source still works', () async {
      final source = sourceRunning('while (id === "loop") {} return [];');
      await expectLater(source.pages('loop'), throwsA(isA<SourceException>()));
      expect(await source.pages('fine'), isEmpty);
    });

    test('running out of memory is contained', () async {
      final source = sourceRunning(
        'const a = []; while (id === "mem") a.push("x".repeat(1e6) + a.length); return [];',
      );
      await expectLater(source.pages('mem'), throwsA(isA<SourceException>()));
      expect(await source.pages('fine'), isEmpty);
    });

    test(
      'a scraping bug is explained; a deliberate error is passed on',
      () async {
        final bug = sourceRunning(
          'return parseHtml("<p>").selectOne("b").text;',
        );
        await expectLater(bug.pages(''), failsWith('site may have changed'));
        final onPurpose = sourceRunning('throw new Error("Members only");');
        await expectLater(onPurpose.pages(''), failsWith('Members only'));
      },
    );

    test('bad data names the field', () {
      final source = sourceRunning('return [{ url: "/relative.jpg" }];');
      expect(
        source.pages(''),
        throwsA(
          isA<SourceException>().having(
            (e) => '${e.cause}',
            'cause',
            contains('"url"'),
          ),
        ),
      );
    });

    test('scripts that do not register properly are refused', () {
      JsMediaSource load(String script) =>
          JsMediaSource.load(manifest: manifestWith(), script: script);
      expect(() => load(''), throwsA(isA<SourceException>()));
      expect(() => load('registerSource({})'), throwsA(isA<SourceException>()));
      expect(() => load('syntax error'), throwsA(isA<SourceException>()));
    });

    test('closing a source ends calls that are waiting', () async {
      final never = Completer<http.Response>();
      final source = sourceRunning(
        'await http.get("https://good.test/");',
        onRequest: (_) => never.future,
      );
      final call = expectLater(source.pages(''), failsWith('was closed'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      source.dispose();
      await call;
      never.complete(http.Response('late', 200));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(source.pages(''), failsWith('was closed'));
    });
  });

  group('installing', () {
    test('a script that does not match its checksum is refused', () {
      final client = RepositoryClient(
        MockClient((_) async => http.Response('tampered', 200)),
      );
      final listing = ExtensionListing(
        manifest: manifestWith(),
        scriptUrl: Uri.parse('https://repo.test/main.js'),
        sha256: 'abc',
      );
      expect(client.download(listing), failsWith('does not match'));
    });

    test('repositories need https unless they are local', () {
      bool ok(String url) => RepositoryClient.isAcceptableUrl(Uri.parse(url));
      expect(ok('https://example.com/index.json'), isTrue);
      expect(ok('http://localhost:8080/index.json'), isTrue);
      expect(ok('http://10.0.2.2:8080/index.json'), isTrue);
      expect(ok('http://192.168.1.4/index.json'), isTrue);
      expect(ok('http://example.com/index.json'), isFalse);
      expect(ok('http://10.evil.com/index.json'), isFalse);
      expect(ok('file:///etc/passwd'), isFalse);
    });

    test('an extension for another API version is refused', () {
      expect(
        () => JsMediaSource.load(
          manifest: manifestWith({'apiVersion': 99}),
          script: '',
        ),
        failsWith('different version'),
      );
    });
  });
}
