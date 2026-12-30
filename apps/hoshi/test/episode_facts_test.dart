import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/episode_facts.dart';
import 'package:hoshi/core/sources/episode_notes.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart'
    show EpisodeStill, MyAnimeListPages;

void main() {
  test('reads where the opening is', () {
    final parts = EpisodeFactsService.readParts({
      'found': true,
      'results': [
        {
          'interval': {'startTime': 90.5, 'endTime': 180},
          'skipType': 'op',
          'episodeLength': 1440.2,
        },
        {
          'interval': {'startTime': 1300, 'endTime': 1390},
          'skipType': 'mixed-ed',
          'episodeLength': 0,
        },
        {'interval': null, 'skipType': 'recap'},
      ],
    });
    expect(parts.map((p) => p.kind), [PartKind.opening, PartKind.ending]);
    expect(parts.first.start, const Duration(milliseconds: 90500));
    expect(parts.first.fits(const Duration(minutes: 24)), isTrue);
    expect(parts.first.fits(const Duration(minutes: 22)), isFalse);
    expect(parts.last.fits(const Duration(minutes: 22)), isTrue);
    expect(EpisodeFactsService.readParts('nothing'), isEmpty);
  });

  test('asks for filler once a week and leaves it out', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final asked = <String>[];
    var now = DateTime(2026, 5, 1);
    var works = true;
    final client = MockClient((request) async {
      asked.add('${request.url.path}?${request.url.query}');
      if (!works) return http.Response('', 500);
      final first = request.url.query.isEmpty;
      String row(int number, String mark) =>
          '<tr class="episode-list-data"><td class="episode-number" '
          'data-raw="$number"></td><td>'
          '<span class="icon-episode-type-bg">$mark</span></td></tr>';
      return http.Response(
        '<div id="contentWrapper"><table>'
        '${first ? [for (var i = 1; i <= 100; i++) row(i, i == 2 ? 'Filler' : '')].join() : row(104, 'Recap') + row(4, 'Recap')}'
        '</table></div>',
        200,
      );
    });
    final service = EpisodeFactsService(
      client,
      database,
      pages: MyAnimeListPages(client, pause: Duration.zero),
      now: () => now,
    );
    final kinds = await service.kinds(20);
    expect(kinds.filler, {2});
    expect(kinds.recaps, {4, 104});
    expect(asked, ['/anime/20/_/episode?', '/anime/20/_/episode?offset=100']);
    await service.kinds(20);
    expect(asked, hasLength(2));
    // Later it asks again, and keeps what it knows when that fails.
    now = now.add(const Duration(days: 8));
    works = false;
    expect((await service.kinds(20)).filler, {2});
    // It asks twice before it gives up.
    expect(asked, hasLength(4));

    final units = [
      for (var i = 1; i < 6; i++)
        MediaUnit(id: 'e$i', title: '$i', number: i.toDouble()),
    ];
    const all = AppPreferences();
    List<String> left(AppPreferences preferences, {String? kept}) => [
      for (final unit in kinds.pick(units, preferences, kept: kept)) unit.id,
    ];
    expect(left(all), hasLength(5));
    final without = all.having(Settings.skipFiller, true);
    expect(left(without), ['e1', 'e3', 'e4', 'e5']);
    expect(left(without, kept: 'e2'), hasLength(5));
    expect(left(without.having(Settings.skipRecaps, true)), ['e1', 'e3', 'e5']);
    expect(kinds.labelOf(units[1]), 'Filler');
  });

  test('puts together what is known about episodes', () {
    final notes = EpisodeNotes.merge(
      (
        minutes: 24,
        episodes: [
          EpisodeStill(
            1,
            title: 'Another name',
            image: RemoteFile(Uri.parse('https://a.b/1.jpg')),
          ),
          const EpisodeStill(3, title: 'Third'),
        ],
      ),
      {
        'episodes': {
          '1': {
            'title': {'en': 'The ferry`s end'},
            'overview': ' Umi leaves.\nSource: Somewhere',
            'runtime': 48,
            'airdate': '2026-06-11',
            'image': 'nonsense',
          },
          '2': {'title': null, 'image': 7, 'runtime': '24'},
          'S1': {'overview': 'A special'},
        },
      },
    );
    EpisodeNote of(double? number, {String? description}) => notes.of(
      MediaUnit(id: 'x', title: 'x', number: number, description: description),
    );
    final first = of(1);
    expect(first.name, "The ferry's end");
    expect(first.description, 'Umi leaves.');
    expect(first.length, const Duration(minutes: 48));
    expect(first.airedOn, DateTime(2026, 6, 11));
    expect('${first.image!.url}', 'https://a.b/1.jpg');
    expect(of(1, description: 'Its own').description, 'Its own');
    expect(of(2).isEmpty, isTrue);
    expect(of(2).length, const Duration(minutes: 24));
    expect(of(1.5).description, isNull);
    expect(of(null).length, const Duration(minutes: 24));
    expect(EpisodeNotes.readNotes('nothing'), isEmpty);

    String name(String title) =>
        episodeName(MediaUnit(id: 'x', title: title, number: 1), first);
    expect(name('Episode 1'), "1. The ferry's end");
    expect(name('1'), "1. The ferry's end");
    expect(name('The boat'), 'The boat');
  });
}
