import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/tracking/title_match.dart';
import 'package:source_api/source_api.dart';

class _Source implements MediaSource {
  _Source(this.titles);

  final List<String> titles;

  @override
  Future<MediaPage> search(
    String query,
    MediaType type,
    int page, {
    FilterChoices filters = const FilterChoices.none(),
  }) async => MediaPage(
    entries: [
      for (final title in titles)
        MediaEntry(id: title, type: type, title: title),
    ],
    hasNextPage: false,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<String?> find(List<String> names, List<String> atSource) async =>
      (await findAtSource(_Source(atSource), MediaType.anime, names))?.title;

  test('ignores case and punctuation', () async {
    expect(
      await find(
        ["Kumo's Journey: Again!"],
        ['Other', 'KUMOS JOURNEY - AGAIN'],
      ),
      'KUMOS JOURNEY - AGAIN',
    );
  });

  test('knows a title by any of its names', () async {
    expect(
      await find(['The Quiet Sea', 'Shizuka na Umi'], ['Shizuka na umi']),
      'Shizuka na umi',
    );
  });

  test('does not mix up seasons', () async {
    expect(await find(['Star Road'], ['Star Road 2']), isNull);
    expect(
      await find(['Star Road Season 2'], ['Star Road', 'Star Road 2nd Season']),
      'Star Road 2nd Season',
    );
  });

  test('prefers nothing to something doubtful', () async {
    expect(await find(['Star Road'], ['Star Kitchen']), isNull);
    expect(await find(['Star Road'], []), isNull);
  });

  test('a word more is another title', () async {
    expect(await find(['Koimonogatari'], ['Hoshi no Koimonogatari']), isNull);
    expect(
      await find(['The Wandering Lighthouse'], ['Wandering Lighthouse']),
      'Wandering Lighthouse',
    );
  });

  test('works with names in Japanese', () {
    expect(similarity('月の道', '月の道'), 1);
    expect(similarity('月の道', '海の家'), lessThan(.5));
  });
}
