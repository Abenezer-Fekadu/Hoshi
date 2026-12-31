import 'media.dart';
import 'tracker.dart';

/// What to change on a list after episode or chapter [finished] was finished
/// on [today], or null for nothing.
///
/// This runs without anybody watching, so it only ever moves a list forward,
/// and it leaves dates alone that are already there. Without [completes], the
/// last one does not move the title to what is completed.
ListChange? advance(
  TrackedState state,
  int finished, {
  required DateTime today,
  bool completes = true,
}) {
  final (:entry, :unitCount) = state;
  if (finished == 0 && (entry == null || entry.status == ListStatus.planning)) {
    // A chapter 0 counts as none, but somebody has begun.
    return ListChange(
      status: ListStatus.current,
      progress: 0,
      startedOn: entry?.startedOn == null ? (date: today) : null,
    );
  }
  if (finished < 1) return null;
  // Some sites count on from the season before. Saving that would be wrong.
  if (unitCount != null && finished > unitCount) return null;
  if (entry != null) {
    // Watching something again starts with choosing "Rewatching".
    if (entry.status == ListStatus.completed) return null;
    if (finished <= entry.progress) return null;
  }
  final done = completes && finished == unitCount;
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

/// What to do with a title on a list whose last episodes or chapters turned out
/// not to be finished.
sealed class StepBack {
  const StepBack();
}

/// Nothing was finished, and there is nothing else to keep.
class TakeOff extends StepBack {
  const TakeOff();
}

class GoBack extends StepBack {
  const GoBack(this.change);

  final ListChange change;
}

/// Sets a list back to [finished] when somebody took back what comes after it,
/// or null for nothing.
///
/// [seen] is how far the list was when they did. One that is further along by
/// now has moved on somewhere else, and is left alone. [before] is what the
/// list said until the last one was finished, if that is known.
StepBack? stepBack(
  ListEntry? entry, {
  required int finished,
  required int seen,
  ({ListEntry? entry})? before,
}) {
  if (entry == null || entry.progress <= finished || entry.progress > seen) {
    return null;
  }
  final own = entry.score != 0 || entry.notes.isNotEmpty;
  if (before != null &&
      finished == entry.progress - 1 &&
      (before.entry?.progress ?? 0) <= finished) {
    final then = before.entry;
    if (then == null && !own) return const TakeOff();
    if (then != null) {
      final change = onlyFields(overwrite(then, entry)!, const {
        ListField.place,
        ListField.dates,
        ListField.repeats,
      });
      return GoBack(change);
    }
  }
  final again = entry.status == ListStatus.repeating || entry.repeats > 0;
  if (finished == 0 && !again) {
    if (!own && entry.volumes == 0) return const TakeOff();
    return GoBack(
      ListChange(
        status: ListStatus.planning,
        progress: 0,
        startedOn: entry.startedOn == null ? null : (date: null),
        finishedOn: entry.finishedOn == null ? null : (date: null),
      ),
    );
  }
  final wasDone = entry.status == ListStatus.completed;
  return GoBack(
    ListChange(
      status: wasDone ? ListStatus.current : null,
      progress: finished,
      finishedOn: wasDone && entry.finishedOn != null ? (date: null) : null,
    ),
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
  if (other == null) return _all(after);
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

/// What to change so that a list also has what [from] says about a title, or
/// null for nothing. [to] is the title's place on that list.
///
/// This is for bringing whole lists together. Nothing on the other list is
/// lost: it only moves forward, and gets what it does not have yet.
ListChange? catchUp(ListEntry from, ListEntry? to) {
  if (to == null) return _all(from);
  final done = to.status == ListStatus.completed;
  // Watching something again is not less than having finished it.
  final again =
      from.status == ListStatus.completed && to.status == ListStatus.repeating;
  final further =
      !done &&
      !again &&
      (from.progress > to.progress ||
          (from.progress == to.progress &&
              from.status == ListStatus.completed));
  final change = ListChange(
    status: further && from.status != to.status ? from.status : null,
    progress: further && from.progress != to.progress ? from.progress : null,
    volumes: from.volumes > to.volumes ? from.volumes : null,
    score: to.score == 0 && from.score != 0 ? from.score : null,
    repeats: from.repeats > to.repeats ? from.repeats : null,
    startedOn: to.startedOn == null ? _date(from.startedOn) : null,
    finishedOn: to.finishedOn == null ? _date(from.finishedOn) : null,
    notes: to.notes.isEmpty && from.notes.isNotEmpty ? from.notes : null,
  );
  return change.isEmpty ? null : change;
}

/// What to change so that a list says the same as [from] about a title, also
/// where that goes back, or null for nothing.
ListChange? overwrite(ListEntry from, ListEntry? to) {
  if (to == null) return _all(from);
  T? other<T>(T value, T there) => value == there ? null : value;
  DateChange? date(DateTime? value, DateTime? there) =>
      value == there ? null : (date: value);
  final change = ListChange(
    status: other(from.status, to.status),
    progress: other(from.progress, to.progress),
    volumes: other(from.volumes, to.volumes),
    score: other(from.score, to.score),
    repeats: other(from.repeats, to.repeats),
    startedOn: date(from.startedOn, to.startedOn),
    finishedOn: date(from.finishedOn, to.finishedOn),
    notes: other(from.notes, to.notes),
  );
  return change.isEmpty ? null : change;
}

/// The parts of a list entry that can be carried over separately.
enum ListField { place, score, dates, repeats, notes }

/// [change] with only what belongs to [fields].
ListChange onlyFields(ListChange change, Set<ListField> fields) {
  T? of<T>(ListField field, T? value) => fields.contains(field) ? value : null;
  return ListChange(
    status: of(ListField.place, change.status),
    progress: of(ListField.place, change.progress),
    volumes: of(ListField.place, change.volumes),
    score: of(ListField.score, change.score),
    repeats: of(ListField.repeats, change.repeats),
    startedOn: of(ListField.dates, change.startedOn),
    finishedOn: of(ListField.dates, change.finishedOn),
    notes: of(ListField.notes, change.notes),
  );
}

ListChange _all(ListEntry entry) {
  T? some<T>(T value, T none) => value == none ? null : value;
  return ListChange(
    status: entry.status,
    progress: entry.progress,
    volumes: some(entry.volumes, 0),
    score: some(entry.score, 0),
    repeats: some(entry.repeats, 0),
    startedOn: _date(entry.startedOn),
    finishedOn: _date(entry.finishedOn),
    notes: some(entry.notes, ''),
  );
}

DateChange? _date(DateTime? date) => date == null ? null : (date: date);
