import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/net/names.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/video_choice.dart';
import 'package:source_api/source_api.dart';

VideoServer _server(String name, {VideoAudio? audio, String? language}) =>
    VideoServer(id: name, name: name, audio: audio, language: language);

void main() {
  final servers = [
    _server('Moon', audio: VideoAudio.sub, language: 'en'),
    _server('Star', audio: VideoAudio.sub, language: 'fr'),
    _server('Comet', audio: VideoAudio.sub),
  ];
  List<String> order(ServerChoice choice, {String? chosen}) => [
    for (final server in inOrderOfChoice(
      choice.allowed(servers),
      chosen: chosen,
      audio: VideoAudio.sub,
      choice: choice,
    ))
      server.name,
  ];

  test('servers follow the order, the switches and the languages', () {
    expect(order(const ServerChoice()), ['Moon', 'Star', 'Comet']);
    final known = readServers('+comet\n-Star\n+Moon');
    expect(order(ServerChoice(known: known)), ['Comet', 'Moon']);
    expect(order(ServerChoice(known: known), chosen: 'Moon, Subtitled'), [
      'Moon',
      'Comet',
    ]);
    expect(order(const ServerChoice(languages: {'fr'})), ['Star', 'Comet']);
    expect(
      () => order(ServerChoice(known: readServers('-Moon\n-Star\n-Comet'))),
      throwsA(isA<SourceException>()),
    );
    expect(writeServers(known), '+comet\n-Star\n+Moon');
  });

  test('new servers are added once, and choices can be forgotten', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final preferences = container.read(preferencesProvider.notifier);
    await preferences.set(Settings.servers, '-Star');
    await learnServers(preferences, [
      ...servers,
      _server(' moon '),
    ], extension: 'a');
    expect(preferences.current.get(Settings.servers), '-Star\n+Moon\n+Comet');

    await preferences.set(Settings.server('a'), 'Moon');
    await preferences.forgetServerChoices();
    expect(preferences.current.get(Settings.server('a')), '');
    expect(preferences.current.get(Settings.servers), startsWith('-Star'));
  });

  test('an extension can have its own way of playing', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final preferences = container.read(preferencesProvider.notifier);
    await learnServers(preferences, servers, extension: 'a');
    await learnServers(preferences, [_server('Sun')], extension: 'b');
    List<String> met(String id) => [
      for (final server in serversAt(preferences.current, id)) server.name,
    ];
    expect(met('a'), ['Moon', 'Star', 'Comet']);
    expect(met('b'), ['Sun']);

    await preferences.set(Settings.serversOf('a'), '+Comet\n-Moon');
    expect(order(ServerChoice.of(preferences.current, 'a')), ['Comet', 'Star']);
    expect(order(ServerChoice.of(preferences.current, 'b')), [
      'Moon',
      'Star',
      'Comet',
    ]);
    // One that is switched off everywhere stays so where nothing else is said.
    await preferences.set(Settings.servers, '+Moon\n-Star');
    expect(order(ServerChoice.of(preferences.current, 'a')), ['Comet']);

    await preferences.set(Settings.qualityOf('a'), VideoQuality.p480.name);
    await preferences.set(Settings.audioOf('a'), VideoAudio.dub.name);
    expect(qualityFor(preferences.current, 'a'), VideoQuality.p480);
    expect(qualityFor(preferences.current, 'b'), VideoQuality.best);
    expect(audioFor(preferences.current, 'a'), VideoAudio.dub);
    expect(audioFor(preferences.current, 'b'), VideoAudio.sub);

    await preferences.set(Settings.audioOffAt('b'), 'sub');
    expect(
      () => order(ServerChoice.of(preferences.current, 'b')),
      throwsA(isA<SourceException>()),
    );
  });

  group('names of sites', () {
    late List<String> asked;
    late Object? blocked;
    late String answer;
    late SiteNames names;

    setUp(() {
      asked = [];
      blocked = null;
      answer = '203.0.113.7';
      names = SiteNames(
        lookup: (host) async => blocked == null
            ? [InternetAddress('198.51.100.1')]
            : blocked is InternetAddress
            ? [blocked! as InternetAddress]
            : throw SocketException('$blocked'),
        ask: (url) async {
          asked.add('${url.host} ${url.queryParameters['type']}');
          if (url.host == '1.1.1.1' && answer == 'only google') {
            throw const SocketException('No route');
          }
          final v6 = answer.contains(':');
          if (v6 != (url.queryParameters['type'] == 'AAAA')) return '{}';
          return jsonEncode({
            'Answer': [
              {'type': 5, 'data': 'other.example.com.', 'TTL': 9},
              {
                'type': v6 ? 28 : 1,
                'data': answer == 'only google' ? '203.0.113.8' : answer,
                'TTL': 300,
              },
            ],
          });
        },
      );
    });

    Future<String?> find([String host = 'example.com']) async =>
        (await names.find(host))?.single.address;

    test('are looked up as usual unless that fails', () async {
      expect(await find(), isNull);
      names.mode = NameLookup.automatic;
      expect(await find(), isNull);
      expect(asked, isEmpty);

      blocked = 'refused';
      expect(await find(), '203.0.113.7');
      expect(await find(), '203.0.113.7');
      expect(asked, ['1.1.1.1 A']);

      blocked = InternetAddress('0.0.0.0');
      expect(await find('other.example.com'), '203.0.113.7');
      answer = 'only google';
      expect(await find('third.example.com'), '203.0.113.8');
    });

    test('can always come from one service, but not for nearby ones', () async {
      names.mode = NameLookup.quad9;
      answer = '2001:db8::1';
      expect(await find(), '2001:db8::1');
      expect(asked, ['9.9.9.9 A', '9.9.9.9 AAAA']);
      for (final host in ['localhost', '192.168.1.4', 'nas.local']) {
        expect(await find(host), isNull);
      }
      expect(asked, hasLength(2));
    });

    test('a request goes to the address that was found', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        request.response
          ..write('Hello from ${request.headers.host}')
          ..close();
      });
      addTearDown(() => server.close(force: true));
      names.mode = NameLookup.cloudflare;
      answer = '127.0.0.1';
      final client = HttpClient()
        ..findProxy = ((_) => 'DIRECT')
        ..connectionFactory = names.connect;
      addTearDown(client.close);
      final request = await client.getUrl(
        Uri.parse('http://blocked.example.com:${server.port}/'),
      );
      final response = await request.close();
      expect(
        await response.transform(utf8.decoder).join(),
        'Hello from blocked.example.com',
      );
    });
  });
}
