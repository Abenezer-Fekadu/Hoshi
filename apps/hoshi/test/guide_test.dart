import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/features/about/help.dart';
import 'package:source_api/source_api.dart';

SourceManifest _manifest(List<String> hosts, [String? website]) =>
    SourceManifest.fromJson({
      'id': 'one',
      'name': 'One',
      'version': 1,
      'apiVersion': 1,
      'language': 'en',
      'types': ['manga'],
      'hosts': hosts,
      'website': ?website,
    });

void main() {
  test('every info button leads to the guide on the website', () {
    expect(
      '${HelpTopic.downloads.address}',
      'https://lumen-hoshi-web.vercel.app/hoshi/guide/#downloads',
    );
    final headings = {
      for (final line in File('../../docs/guide.md').readAsLinesSync())
        if (line.startsWith('## '))
          line.substring(3).toLowerCase().replaceAll(' ', '-'),
    };
    // Older versions of the app lead here, and on from here.
    for (final topic in HelpTopic.values) {
      expect(headings, contains(topic.anchor));
    }
  });

  test('finds the site of an extension', () {
    expect(
      _manifest(['cdn.moon.test', 'moon.test']).site,
      Uri.parse('https://moon.test'),
    );
    expect(_manifest(['*.moon.test']).site, Uri.parse('https://moon.test'));
    // A server at home has no page for everybody.
    expect(_manifest(['192.168.1.4', 'localhost']).site, isNull);
    expect(_manifest([]).site, isNull);
    expect(
      _manifest(['moon.test'], 'https://www.moon.test/read').site,
      Uri.parse('https://www.moon.test/read'),
    );
    expect(
      _manifest(['moon.test'], 'javascript:alert(1)').site,
      Uri.parse('https://moon.test'),
    );
  });
}
