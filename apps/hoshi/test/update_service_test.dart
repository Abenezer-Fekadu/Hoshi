import 'dart:async';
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

  test('finds the package for this kind of processor', () {
    Map<String, Object?> package(String name, int size) => {
      'name': name,
      'size': size,
      'digest': 'sha256:${sha256.convert([size])}',
      'browser_download_url': 'https://example.com/$name',
    };
    int? sizeFor(String processor, List<Map<String, Object?>> assets) =>
        Release.parse({
          ..._json('v1.0.0'),
          'assets': assets,
        }, processor: processor)!.package?.size;
    final all = [
      package('hoshi-arm64-v8a-1.0.0.apk', 1),
      package('hoshi-1.0.0.apk', 9),
      package('hoshi-armeabi-v7a-1.0.0.apk', 2),
      package('hoshi-x86_64-1.0.0.apk', 3),
    ];
    expect(sizeFor('arm64-v8a', all), 1);
    expect(sizeFor('armeabi-v7a', all), 2);
    expect(sizeFor('x86_64', all), 3);
    expect(sizeFor('riscv64', all), 9);
    // One that cannot run here is never offered.
    expect(sizeFor('x86_64', [all.first]), isNull);
    expect(sizeFor('arm64-v8a', [all[1]]), 9);
  });

  test('finds the file for this kind of computer', () {
    String? nameFor(String system, {String? about, String? image}) {
      final ending = fileForComputer(
        system,
        environment: {'APPIMAGE': ?image},
        linux: () => about ?? (throw const FileSystemException()),
      );
      if (ending == null) return null;
      final download = Release.parse({
        ..._json('v1.2.0'),
        'assets': [
          for (final end in [
            '.apk',
            '-linux-x86_64.AppImage',
            '-linux-x86_64.deb',
            '-linux-x86_64.pkg.tar.zst',
            '-linux-x86_64.rpm',
            '-macos.dmg',
            '-windows-portable.zip',
            '-windows-setup.exe',
          ])
            {
              'name': 'hoshi-1.2.0$end',
              'browser_download_url': 'https://example.org/hoshi-1.2.0$end',
            },
        ],
      }, computer: ending)!.download!;
      return download.pathSegments.last.replaceFirst('hoshi-1.2.0', '');
    }

    expect(nameFor('android'), isNull);
    expect(nameFor('ios'), isNull);
    expect(nameFor('windows'), '-windows-setup.exe');
    expect(nameFor('macos'), '-macos.dmg');
    const linux = '-linux-x86_64';
    expect(nameFor('linux'), '$linux.AppImage');
    for (final (about, end) in [
      ('NAME="Arch Linux"\nID=arch\n', 'pkg.tar.zst'),
      ('ID=manjaro\nID_LIKE=arch\n', 'pkg.tar.zst'),
      ('ID=ubuntu\nID_LIKE=debian\n', 'deb'),
      ('ID=linuxmint\nID_LIKE="ubuntu debian"\n', 'deb'),
      ('ID=fedora\n', 'rpm'),
      ('ID="opensuse-tumbleweed"\nID_LIKE="opensuse suse"\n', 'rpm'),
      ('ID=void\nPRETTY_NAME="not arch"\n', 'AppImage'),
    ]) {
      expect(nameFor('linux', about: about), '$linux.$end', reason: about);
      expect(
        nameFor('linux', about: about, image: '/home/me/Hoshi.AppImage'),
        '$linux.AppImage',
      );
    }
    expect(
      Release.parse(_json('v1.2.0'), computer: '.deb')!.download,
      isNull,
      reason: 'Earlier versions have none.',
    );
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

  test('goes on where it was interrupted', () async {
    final asked = <String?>[];
    var most = 2000;
    UpdateService broken({bool resumes = true}) => UpdateService(
      MockClient.streaming((request, _) async {
        final range = request.headers['range'];
        asked.add(range);
        final from = range == null || !resumes
            ? 0
            : int.parse(range.substring('bytes='.length, range.length - 1));
        Stream<List<int>> body() async* {
          final end = most < _apk.length ? most : _apk.length;
          yield _apk.sublist(from, end);
          if (end < _apk.length) throw http.ClientException('Lost');
        }

        return http.StreamedResponse(body(), from == 0 ? 200 : 206);
      }),
      folder: () async => Directory('${folder.path}/updates'),
    );
    await expectLater(
      broken().download(release, (_) {}),
      _failsWith('goes on'),
    );
    most = 3000;
    await expectLater(
      broken().download(release, (_) {}),
      _failsWith('goes on'),
    );
    most = 9000;
    final first = <double>[];
    final file = await broken().download(release, first.add);
    expect(await file.readAsBytes(), _apk);
    expect(asked, [null, 'bytes=2000-', 'bytes=3000-']);
    expect(first.first, 1);

    // One that does not know ranges sends everything.
    await file.delete();
    most = 2000;
    await expectLater(
      broken().download(release, (_) {}),
      _failsWith('goes on'),
    );
    most = 9000;
    final again = await broken(resumes: false).download(release, (_) {});
    expect(await again.readAsBytes(), _apk);
  });

  test('stops when asked to, and keeps what is there', () async {
    final stop = Completer<void>();
    final slow = UpdateService(
      MockClient.streaming((_, _) async {
        Stream<List<int>> body() async* {
          yield _apk.sublist(0, 1000);
          await Future<void>.delayed(const Duration(milliseconds: 5));
          yield _apk.sublist(1000);
        }

        return http.StreamedResponse(body(), 200);
      }),
      folder: () async => Directory('${folder.path}/updates'),
    );
    await expectLater(
      slow.download(release, (_) => stop.complete(), stop: stop.future),
      throwsA(isA<UpdateStopped>()),
    );
    final left = Directory('${folder.path}/updates').listSync().single as File;
    expect(left.path, endsWith('.part'));
    expect(left.lengthSync(), 1000);
  });

  test('finds what waits to be installed', () async {
    final updates = Directory('${folder.path}/updates');
    Future<String?> find(String installed) async =>
        '${(await service().downloaded(Version.parse(installed)))?.version}';
    expect(await find('1.0.0'), 'null');
    await service().download(release, (_) {});
    File('${updates.path}/hoshi-1.1.0.apk').createSync();
    File('${updates.path}/hoshi-1.3.0.apk.abc.part').createSync();
    expect(await find('1.0.0'), '1.2.0');
    expect(File('${updates.path}/hoshi-1.1.0.apk').existsSync(), isFalse);
    // Once it is installed, nobody needs it any more.
    expect(await find('1.2.0'), 'null');
    expect(File('${updates.path}/hoshi-1.2.0.apk').existsSync(), isFalse);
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
