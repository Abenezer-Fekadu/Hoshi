import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/updates/release.dart';
import 'package:hoshi/core/updates/update_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pub_semver/pub_semver.dart';

final _apk = List.generate(5000, (i) => i % 251);

Map<String, Object?> _json(String tag, {bool prerelease = false}) => {
  'tag_name': tag,
  'html_url': 'https://github.com/x/y/releases/tag/$tag',
  'body': 'Notes for $tag\r\n',
  'draft': false,
  'prerelease': prerelease,
  'published_at': '2026-01-02T03:04:05Z',
  'assets': [
    {
      'name': 'source.zip',
      'browser_download_url': 'https://example.com/source.zip',
    },
    {
      'name': 'hoshi.apk',
      'size': _apk.length,
      'digest': 'sha256:${sha256.convert(_apk)}',
      'browser_download_url': 'https://example.com/hoshi.apk',
    },
  ],
};

Matcher _failsWith(String text) => throwsA(
  isA<UpdateException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  late Directory folder;
  late List<int> served;
  var downloads = 0;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('hoshi-updates');
    served = _apk;
    downloads = 0;
  });
  tearDown(() => folder.deleteSync(recursive: true));

  UpdateService service() => UpdateService(
    MockClient((request) async {
      downloads++;
      return http.Response.bytes(served, 200);
    }),
    folder: () async => Directory('${folder.path}/updates'),
  );
  final release = Release.parse(_json('v1.2.0'))!;

  test('reads releases, newest first, without unfinished ones', () async {
    final releases = await UpdateService(
      MockClient(
        (_) async => http.Response(
          jsonEncode([
            _json('v0.9.0'),
            _json('v0.10.0'),
            _json('v2.0.0', prerelease: true),
            _json('v2.0.0-beta.1'),
            _json('nightly'),
            'nonsense',
          ]),
          200,
        ),
      ),
    ).releases();
    expect(releases.map((r) => '${r.version}'), ['0.10.0', '0.9.0']);
    expect(releases.first.notes, 'Notes for v0.10.0');
    expect(releases.first.package!.size, _apk.length);
  });

  test('a package that cannot be checked is not offered', () {
    final json = _json('v1.0.0');
    ((json['assets']! as List).last as Map).remove('digest');
    expect(Release.parse(json)!.package, isNull);
  });

  test('says what is wrong when GitHub does not answer well', () async {
    Future<void> ask(http.Response Function() answer) =>
        UpdateService(MockClient((_) async => answer())).releases();
    await expectLater(
      ask(() => throw http.ClientException('x')),
      _failsWith('connection'),
    );
    await expectLater(ask(() => http.Response('', 403)), _failsWith('hour'));
    await expectLater(ask(() => http.Response('{}', 200)), _failsWith('read'));
  });

  test('collects the notes of every version in between', () {
    final releases = [
      for (final tag in ['v1.0.0', 'v1.1.0', 'v1.2.0', 'v1.3.0'])
        Release.parse(_json(tag))!,
    ];
    List<String> between(String after, [String? upTo]) => [
      for (final release in releasesBetween(
        releases,
        after: Version.parse(after),
        upTo: upTo == null ? null : Version.parse(upTo),
      ))
        '${release.version}',
    ];
    expect(between('1.0.0'), ['1.3.0', '1.2.0', '1.1.0']);
    expect(between('1.0.0', '1.2.0'), ['1.2.0', '1.1.0']);
    expect(between('1.3.0'), isEmpty);
  });

  test('downloads once, and keeps only the latest package', () async {
    final progress = <double>[];
    final old = File('${folder.path}/updates/hoshi-1.1.0.apk')
      ..createSync(recursive: true);
    final file = await service().download(release, progress.add);
    expect(await file.readAsBytes(), _apk);
    expect(progress.last, 1);
    expect(old.existsSync(), isFalse);
    await service().download(release, (_) {});
    expect(downloads, 1);
  });

  test('refuses a file that is not the one published', () async {
    for (final wrong in [
      [..._apk]..[17] ^= 1,
      _apk.sublist(1),
      [..._apk, 1],
    ]) {
      served = wrong;
      await expectLater(
        service().download(release, (_) {}),
        _failsWith('damaged'),
      );
    }
    expect(Directory('${folder.path}/updates').listSync(), isEmpty);
  });
}
