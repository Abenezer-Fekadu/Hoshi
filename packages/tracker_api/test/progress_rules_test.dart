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
    expect(after(on(ListStatus.planning, 0), 0), isNull);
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
}
