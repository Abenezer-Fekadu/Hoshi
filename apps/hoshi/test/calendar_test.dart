import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/calendar.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:source_api/source_api.dart';

import 'support/fake_tracker.dart';

class _Source implements MediaSource {
  var asked = 0;

  @override
  Future<MediaDetails> details(String entryId, MediaType type) async {
    asked++;
    if (entryId == 'down') throw const SourceException('Down');
    final today = DateTime.now();
    return MediaDetails(
      entry: MediaEntry(id: entryId, type: type, title: entryId),
      status: PublishStatus.ongoing,
      units: [
        // Every week, the last one three days ago.
        for (var n = 1; n <= 10; n++)
          MediaUnit(
            id: '$n',
            title: 'Chapter $n',
            number: n.toDouble(),
            publishedAt: dayFrom(today, -3 - (10 - n) * 7),
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a week begins on Monday, or today', () {
    final friday = DateTime(2026, 12, 25, 18);
    expect(daysOf(CalendarSpan.ahead, friday), (
      from: DateTime(2026, 12, 25),
      to: DateTime(2027),
    ));
    expect(daysOf(CalendarSpan.week, friday), (
      from: DateTime(2026, 12, 21),
      to: DateTime(2026, 12, 28),
    ));
    expect(
      daysOf(CalendarSpan.week, DateTime(2026, 12, 21)).from,
      DateTime(2026, 12, 21),
    );
    expect(
      daysOf(CalendarSpan.week, DateTime(2026, 12, 27), 1).from,
      DateTime(2026, 12, 28),
    );
  });

  test('a month ends where the next begins', () {
    expect(daysOf(CalendarSpan.month, DateTime(2026, 12, 25), 1), (
      from: DateTime(2027),
      to: DateTime(2027, 2),
    ));
  });

  test('chapters that came out and the one that is likely next', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final library = LibraryRepository(db);
    for (final id in ['weekly', 'down']) {
      await library.setSaved(
        (sourceId: 's', entryId: id, type: MediaType.manga),
        MediaEntry(id: id, type: MediaType.manga, title: id),
        true,
      );
    }
    final source = _Source();
    ProviderContainer open(AppPreferences preferences) {
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialPreferencesProvider.overrideWithValue(preferences),
          sourceProvider.overrideWith((ref, id) => source),
          trackersProvider.overrideWithValue([FakeTracker()]),
          secretStoreProvider.overrideWithValue(MemorySecrets()),
        ],
      );
      addTearDown(container.dispose);
      container.listen(chapterDaysProvider, (_, _) {});
      return container;
    }

    Future<ChapterDays> done(ProviderContainer container) async {
      await container.read(chapterDaysProvider.future);
      while (container.read(chapterDaysProvider).requireValue.left > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return container.read(chapterDaysProvider).requireValue;
    }

    final found = await done(open(const AppPreferences()));
    final next = found.days.singleWhere((day) => day.expected);
    expect((next.name, next.number), ('weekly', 11));
    expect(next.day, dayFrom(DateTime.now(), 4));
    final last = found.days.singleWhere((day) => day.number == 10);
    expect((last.expected, last.day), (false, dayFrom(DateTime.now(), -3)));
    expect((found.irregular, found.unlinked), (1, 0));

    // Known for some hours, except for the one that did not answer.
    final before = source.asked;
    final again = await done(open(await loadPreferences(db)));
    expect(again.days, hasLength(found.days.length));
    expect(source.asked, before + 1);
  });
}
