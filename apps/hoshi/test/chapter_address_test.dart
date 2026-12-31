import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/sources/open_unit.dart';
import 'package:source_api/source_api.dart';

void main() {
  String? address(String entry, String? page, String unit) => addressOf(
    MediaUnit(id: unit, title: 'Chapter'),
    MediaDetails(
      entry: MediaEntry(id: entry, type: MediaType.manga, title: 'Title'),
      webUrl: page == null ? null : Uri.parse(page),
      units: const [],
    ),
  )?.toString();

  test('knows where a chapter is when ids are addresses', () {
    const site = 'https://example.com';
    expect(
      address('/manga/a/', '$site/manga/a/', '/manga/a/c1/1.html'),
      '$site/manga/a/c1/1.html',
    );
    expect(address('/manga/a', '$site/manga/a?x=1', '/read/7'), '$site/read/7');
    expect(address('a', '$site/title/a', 'a/c1'), '$site/title/a/c1');
    expect(address('a', null, '$site/c1'), '$site/c1');
  });

  test('does not guess', () {
    const site = 'https://example.com';
    expect(address('a', '$site/title/a', '981'), isNull);
    expect(address('17', '$site/title/a', '/api/chapter/1'), isNull);
    expect(address('/api/17', '$site/title/a', '/api/chapter/1'), isNull);
    expect(address('/manga/a', null, '/manga/a/1'), isNull);
  });
}
