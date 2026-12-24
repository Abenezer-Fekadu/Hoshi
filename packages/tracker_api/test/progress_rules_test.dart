import 'package:test/test.dart';
import 'package:tracker_api/tracker_api.dart';

TrackedState on(ListStatus status, int progress, {int? of = 12}) => (
  entry: ListEntry(id: 1, status: status, progress: progress),
  unitCount: of,
);

void main() {
  test('moves forward', () {
    expect(advance(on(ListStatus.current, 3), 4), (status: null, progress: 4));
    expect(advance(on(ListStatus.repeating, 3), 4), (
      status: null,
      progress: 4,
    ));
  });

  test('starting something puts it among what is being watched', () {
    const started = (status: ListStatus.current, progress: 1);
    expect(advance((entry: null, unitCount: 12), 1), started);
    for (final status in [
      ListStatus.planning,
      ListStatus.paused,
      ListStatus.dropped,
    ]) {
      expect(advance(on(status, 0), 1), started);
    }
  });

  test('the last one completes the title', () {
    const done = (status: ListStatus.completed, progress: 12);
    expect(advance(on(ListStatus.current, 11), 12), done);
    expect(advance(on(ListStatus.repeating, 11), 12), done);
    expect(advance(on(ListStatus.current, 11, of: null), 12), (
      status: null,
      progress: 12,
    ));
  });

  test('never moves back or guesses', () {
    expect(advance(on(ListStatus.current, 5), 5), isNull);
    expect(advance(on(ListStatus.current, 5), 2), isNull);
    expect(advance(on(ListStatus.completed, 12), 3), isNull);
    expect(advance(on(ListStatus.current, 5), 25), isNull);
    expect(advance(on(ListStatus.planning, 0), 0), isNull);
  });
}
