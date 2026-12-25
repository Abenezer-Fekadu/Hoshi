import 'media.dart';
import 'tracker.dart';

/// What to change on a list after episode or chapter [finished] was finished
/// on [today], or null for nothing.
///
/// This runs without anybody watching, so it only ever moves a list forward,
/// and it leaves dates alone that are already there.
ListChange? advance(
  TrackedState state,
  int finished, {
  required DateTime today,
}) {
  final (:entry, :unitCount) = state;
  if (finished < 1) return null;
  // Some sites count on from the season before. Saving that would be wrong.
  if (unitCount != null && finished > unitCount) return null;
  if (entry != null) {
    // Watching something again starts with choosing "Rewatching".
    if (entry.status == ListStatus.completed) return null;
    if (finished <= entry.progress) return null;
  }
  final done = finished == unitCount;
  final again = entry?.status == ListStatus.repeating;
  return ListChange(
    status: done
        ? ListStatus.completed
        : again || entry?.status == ListStatus.current
        ? null
        : ListStatus.current,
    progress: finished,
    repeats: done && again ? entry!.repeats + 1 : null,
    startedOn: (entry?.progress ?? 0) == 0 && entry?.startedOn == null
        ? (date: today)
        : null,
    finishedOn: done && entry?.finishedOn == null ? (date: today) : null,
  );
}

/// What to change at a second service after a list was changed by hand from
/// [before] to [after], or null for nothing. [other] is the title's place at
/// that service.
///
/// The two lists may have been apart to begin with. What the person just did
/// is carried over, but a list that is further along is never set back.
ListChange? carryOver(
  ListChange change, {
  required ListEntry? before,
  required ListEntry after,
  required ListEntry? other,
}) {
  if (other == null) {
    DateChange? date(DateTime? value) => value == null ? null : (date: value);
    T? some<T>(T value, T none) => value == none ? null : value;
    return ListChange(
      status: after.status,
      progress: after.progress,
      volumes: some(after.volumes, 0),
      score: some(after.score, 0),
      repeats: some(after.repeats, 0),
      startedOn: date(after.startedOn),
      finishedOn: date(after.finishedOn),
      notes: some(after.notes, ''),
    );
  }
  final inStep = before != null && other.progress == before.progress;
  final catchesUp =
      after.progress > (before?.progress ?? 0) &&
      after.progress > other.progress;
  final place = inStep || catchesUp;
  final carried = ListChange(
    status: !place
        ? null
        : change.status ??
              (catchesUp && after.status != other.status ? after.status : null),
    progress: place ? change.progress : null,
    volumes: place ? change.volumes : null,
    repeats: place ? change.repeats : null,
    startedOn: place ? change.startedOn : null,
    finishedOn: place ? change.finishedOn : null,
    score: change.score,
    // Somebody may have written something else there.
    notes: other.notes == (before?.notes ?? '') ? change.notes : null,
  );
  return carried.isEmpty ? null : carried;
}
