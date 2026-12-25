import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/log/app_log.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hoshi_log');
    addTearDown(() => temp.delete(recursive: true));
  });

  test('keeps to memory until it is asked for a file', () async {
    final folder = Directory('${temp.path}/logs');
    final log = AppLog(folder: () async => folder)
      ..add(LogLevel.info, 'before');
    await log.flush();
    expect(await folder.exists(), false);
    expect(await log.read(), contains('before'));

    log
      ..keep = true
      ..problem('Broken', const FormatException('x'), StackTrace.current);
    final text = await log.read();
    expect(text, stringContainsInOrder(['before', 'Broken', 'app_log_test']));
    expect(await log.size(), greaterThan(0));

    await log.clear();
    expect(log.entries, isEmpty);
    expect(await log.size(), 0);
    log.keep = false;
  });

  test('leaves out what opens an account', () {
    for (final (text, secret) in [
      ('GET https://a.b/c?access_token=abc123&x=1', 'abc123'),
      ('{"refresh_token": "abc123", "x": 1}', 'abc123'),
      ('Authorization: Bearer abc.123-x', 'abc.123-x'),
      ('hoshi://myanimelist?code=abc123', 'abc123'),
      ('hoshi://anilist#access_token=abc123&token_type=Bearer', 'abc123'),
      ('got eyJhbGciOi.eyJzdWIiOi.c2ln there', 'eyJzdWIiOi'),
    ]) {
      expect(withoutSecrets(text), isNot(contains(secret)), reason: text);
    }
    expect(withoutSecrets('Chapter 12: The Key'), 'Chapter 12: The Key');
  });

  test('requests are written down without their question', () async {
    final log = AppLog(folder: () async => temp);
    final client = LoggingClient(
      MockClient((_) async => http.Response('', 404)),
      name: 'site',
      log: log,
    );
    await client.get(Uri.parse('https://a.b/c?q=private'));
    expect(log.entries, isEmpty);
    log.requests = true;
    await client.get(Uri.parse('https://a.b/c?q=private'));
    expect(log.entries.single.text, startsWith('[site] GET a.b/c: 404 in '));
  });
}
