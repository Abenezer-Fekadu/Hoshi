import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

TrackedState on(ListStatus status, int progress, {int? of = 12}) => (
  entry: ListEntry(id: 1, status: status, progress: progress),
  unitCount: of,
);

final today = DateTime(2026, 5, 4);

/// The parts of a change, for comparing.
Object? after(TrackedState state, int finished) {
  final change = advance(state, finished, today: today);
  return change == null
      ? null
      : (status: change.status, progress: change.progress);
}

void main() {
  test('moves forward', () {
    expect(after(on(ListStatus.current, 3), 4), (status: null, progress: 4));
    expect(after(on(ListStatus.repeating, 3), 4), (status: null, progress: 4));
  });

  test('starting something puts it among what is being watched', () {
    const started = (status: ListStatus.current, progress: 1);
    expect(after((entry: null, unitCount: 12), 1), started);
    for (final status in [
      ListStatus.planning,
      ListStatus.paused,
      ListStatus.dropped,
    ]) {
      expect(after(on(status, 0), 1), started);
    }
  });

  test('the last one completes the title', () {
    const done = (status: ListStatus.completed, progress: 12);
    expect(after(on(ListStatus.current, 11), 12), done);
    expect(after(on(ListStatus.repeating, 11), 12), done);
    expect(after(on(ListStatus.current, 11, of: null), 12), (
      status: null,
      progress: 12,
    ));
  });

  test('never moves back or guesses', () {
    expect(after(on(ListStatus.current, 5), 5), isNull);
    expect(after(on(ListStatus.current, 5), 2), isNull);
    expect(after(on(ListStatus.completed, 12), 3), isNull);
    expect(after(on(ListStatus.current, 5), 25), isNull);
    expect(after(on(ListStatus.planning, 0), -1), isNull);
  });

  test('notes when something was started and finished', () {
    final started = advance(on(ListStatus.planning, 0), 1, today: today)!;
    expect(started.startedOn, (date: today));
    expect(started.finishedOn, isNull);

    final done = advance(on(ListStatus.current, 11), 12, today: today)!;
    expect(done.startedOn, isNull);
    expect(done.finishedOn, (date: today));
    expect(done.repeats, isNull);
  });

  test('watching again counts, and keeps the first dates', () {
    final change = advance(
      (
        entry: ListEntry(
          id: 1,
          status: ListStatus.repeating,
          progress: 11,
          repeats: 1,
          startedOn: DateTime(2020),
          finishedOn: DateTime(2021),
        ),
        unitCount: 12,
      ),
      12,
      today: today,
    )!;
    expect(change.repeats, 2);
    expect((change.startedOn, change.finishedOn), (null, null));
  });

  group('carrying a change over to a second list', () {
    ListEntry at(int progress, [ListStatus status = ListStatus.current]) =>
        ListEntry(id: 1, status: status, progress: progress);

    test('counts there too when both are in step', () {
      final change = carryOver(
        const ListChange(progress: 6),
        before: at(5),
        after: at(6),
        other: at(5),
      );
      expect(change?.progress, 6);
      expect(change?.status, isNull);
    });

    test('catches up a list that is behind', () {
      final change = carryOver(
        const ListChange(progress: 6),
        before: at(5),
        after: at(6),
        other: at(0, ListStatus.planning),
      );
      expect(change?.progress, 6);
      expect(change?.status, ListStatus.current);
    });

    test('never sets back a list that is further along, nor when undone', () {
      expect(
        carryOver(
          const ListChange(progress: 6),
          before: at(5),
          after: at(6),
          other: at(9),
        ),
        isNull,
      );
      expect(
        carryOver(
          const ListChange(progress: 5, status: ListStatus.current),
          before: at(6),
          after: at(5),
          other: at(9),
        ),
        isNull,
      );
      expect(
        carryOver(
          const ListChange(status: ListStatus.planning),
          before: null,
          after: at(0, ListStatus.planning),
          other: at(12, ListStatus.completed),
        ),
        isNull,
      );
    });

    test('undoes what it did', () {
      final change = carryOver(
        const ListChange(progress: 5),
        before: at(6),
        after: at(5),
        other: at(6),
      );
      expect(change?.progress, 5);
    });

    test('adds the whole entry where there is none', () {
      final change = carryOver(
        const ListChange(score: 80),
        before: at(5),
        after: const ListEntry(
          id: 1,
          status: ListStatus.paused,
          progress: 5,
          score: 80,
        ),
        other: null,
      );
      expect(change?.status, ListStatus.paused);
      expect(change?.progress, 5);
      expect(change?.score, 80);
      expect(change?.volumes, isNull);
    });

    test('leaves other notes alone, but always takes a score', () {
      final change = carryOver(
        const ListChange(score: 70, notes: 'Mine'),
        before: at(5),
        after: at(5),
        other: const ListEntry(
          id: 1,
          status: ListStatus.current,
          progress: 2,
          notes: 'Written there',
        ),
      );
      expect(change?.score, 70);
      expect(change?.notes, isNull);
    });
  });

  group('overwrite and onlyFields', () {
    const more = ListEntry(
      id: 1,
      status: ListStatus.completed,
      progress: 12,
      score: 90,
      notes: 'Good',
    );
    final less = ListEntry(
      id: 2,
      status: ListStatus.current,
      progress: 3,
      startedOn: DateTime(2026),
    );

    test('goes back and clears, but only where something differs', () {
      final change = overwrite(less, more)!;
      expect((change.status, change.progress), (ListStatus.current, 3));
      expect((change.score, change.notes), (0, ''));
      expect(change.startedOn?.date, DateTime(2026));
      expect(change.finishedOn, isNull);
      expect(overwrite(more, more), isNull);
      expect(overwrite(more, null)!.progress, 12);
    });

    test('takes only the fields that were chosen', () {
      final change = overwrite(more, less)!;
      final scores = onlyFields(change, {ListField.score});
      expect((scores.score, scores.progress, scores.notes), (90, null, null));
      expect(onlyFields(change, {}).isEmpty, isTrue);
    });
  });

  group('going back', () {
    ListEntry entry(
      ListStatus status,
      int progress, {
      int score = 0,
      int repeats = 0,
      DateTime? finishedOn,
    }) => ListEntry(
      id: 1,
      status: status,
      progress: progress,
      score: score,
      repeats: repeats,
      finishedOn: finishedOn,
    );

    test('takes one off', () {
      final back = stepBack(
        entry(ListStatus.current, 5),
        finished: 4,
        seen: 5,
      )!;
      final change = (back as GoBack).change;
      expect((change.status, change.progress), (null, 4));
    });

    test('a completed title is being watched again', () {
      final back = stepBack(
        entry(ListStatus.completed, 12, finishedOn: today),
        finished: 11,
        seen: 12,
      )!;
      final change = (back as GoBack).change;
      expect((change.status, change.progress), (ListStatus.current, 11));
      expect(change.finishedOn, (date: null));
    });

    test('nothing left takes it off, unless there is more to keep', () {
      expect(
        stepBack(entry(ListStatus.current, 1), finished: 0, seen: 1),
        isA<TakeOff>(),
      );
      final scored = stepBack(
        entry(ListStatus.current, 1, score: 80),
        finished: 0,
        seen: 1,
      )!;
      expect((scored as GoBack).change.status, ListStatus.planning);
      final again = stepBack(
        entry(ListStatus.repeating, 1),
        finished: 0,
        seen: 1,
      )!;
      expect((again as GoBack).change.status, isNull);
    });

    test('brings back what was there before', () {
      final planned = stepBack(
        entry(ListStatus.current, 1),
        finished: 0,
        seen: 1,
        before: (entry: entry(ListStatus.planning, 0)),
      )!;
      expect((planned as GoBack).change.status, ListStatus.planning);
      final repeated = stepBack(
        entry(ListStatus.completed, 12, repeats: 1),
        finished: 11,
        seen: 12,
        before: (entry: entry(ListStatus.repeating, 11)),
      )!;
      final change = (repeated as GoBack).change;
      expect((change.status, change.repeats), (ListStatus.repeating, 0));
    });

    test('never touches one that is elsewhere', () {
      expect(stepBack(null, finished: 4, seen: 5), isNull);
      expect(
        stepBack(entry(ListStatus.current, 3), finished: 4, seen: 5),
        isNull,
      );
      expect(
        stepBack(entry(ListStatus.current, 9), finished: 4, seen: 5),
        isNull,
      );
    });
  });
}
