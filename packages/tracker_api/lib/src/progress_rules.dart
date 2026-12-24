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
