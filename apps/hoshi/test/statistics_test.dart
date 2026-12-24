import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/statistics.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

void main() {
  ListItem item(
    ListStatus status, {
    int progress = 0,
    int repeats = 0,
    int score = 0,
    List<String> genres = const ['Drama'],
  }) => ListItem(
    CatalogMedia(
      ids: const MediaIds(anilist: 1),
      type: MediaType.anime,
      titles: const MediaTitles(english: 'T'),
      unitCount: 12,
      minutesPerUnit: 24,
      score: 70,
      genres: genres,
    ),
    ListEntry(
      id: 1,
      status: status,
      progress: progress,
      repeats: repeats,
      score: score,
    ),
  );

  test('adds up a list', () {
    final numbers = ListStatistics.of([
      item(ListStatus.completed, progress: 12, repeats: 1, score: 90),
      item(
        ListStatus.current,
        progress: 4,
        score: 80,
        genres: ['Drama', 'Mystery'],
      ),
      item(ListStatus.dropped, progress: 2, score: 5, genres: ['Mystery']),
      item(ListStatus.planning, genres: ['Horror']),
    ]);
    expect((numbers.titles, numbers.started, numbers.units), (4, 3, 30));
    expect(numbers.minutes, 30 * 24);
    expect(numbers.unitsLeft, 8);
    expect(numbers.genres.map((g) => (g.key, g.value)), [
      ('Drama', 2),
      ('Mystery', 2),
    ]);
    expect(numbers.scores, [1, 0, 0, 0, 0, 0, 0, 1, 1, 0]);
    expect(numbers.meanScore, closeTo(5.83, .01));
    expect(numbers.aboveOthers, closeTo(-1.17, .01));
    expect(ListStatistics.of(const []).meanScore, isNull);
  });

  test('counts days in a row, also before today has begun', () {
    final now = DateTime(2026, 12, 24, 8);
    ActivityStatistics on(List<int> days) => ActivityStatistics([
      for (final day in days)
        (day: DateTime(2026, 12, day, 23, 30), finished: day.isEven),
    ], now);
    expect(on([24, 23, 23, 22, 20]).streak, 3);
    expect(on([23, 22]).streak, 2);
    expect(on([22, 21]).streak, 0);
    expect(on([24, 23]).finishedUnits, 1);
    expect(on([24, 23]).busiestWeekday, isNull);
    // The 21st was a Monday.
    expect(on([21, 14, 7, 21, 14, 7, 21, 14, 7, 23]).busiestWeekday, 1);
  });

  test('says how long that is', () {
    expect(formatMinutes(20), '20 min');
    expect(formatMinutes(344), '5 h 44 min');
    expect(formatMinutes(1440 * 3 + 250), '3 d 4 h');
  });
}
