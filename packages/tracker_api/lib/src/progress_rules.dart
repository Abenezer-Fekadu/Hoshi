import 'media.dart';
import 'tracker.dart';

/// What to change on a list after episode or chapter [finished] was finished,
/// or null for nothing.
///
/// This runs without anybody watching, so it only ever moves a list forward.
({ListStatus? status, int progress})? advance(
  TrackedState state,
  int finished,
) {
  final (:entry, :unitCount) = state;
  if (finished < 1) return null;
  // Some sites count on from the season before. Saving that would be wrong.
  if (unitCount != null && finished > unitCount) return null;
  if (entry != null) {
    // Watching something again starts with choosing "Rewatching".
    if (entry.status == ListStatus.completed) return null;
    if (finished <= entry.progress) return null;
  }
  final status = finished == unitCount
      ? ListStatus.completed
      : switch (entry?.status) {
          ListStatus.current || ListStatus.repeating => null,
          _ => ListStatus.current,
        };
  return (status: status, progress: finished);
}
