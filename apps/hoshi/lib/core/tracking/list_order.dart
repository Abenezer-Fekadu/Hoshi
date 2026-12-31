import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';

/// Whether a list shows [item]. With [onlyNew], not what the person is up to
/// date with, and with [onlyOngoing], not what has ended. Titles that are
/// finished or given up have nothing new, so they stay as they are.
bool isShown(
  ListItem item, {
  required bool onlyNew,
  required bool onlyOngoing,
  DateTime? now,
}) {
  final ListItem(:media, :entry) = item;
  if (entry.status == ListStatus.completed ||
      entry.status == ListStatus.dropped) {
    return true;
  }
  if (onlyOngoing && media.status == AiringStatus.finished) return false;
  final out = media.releasedAt(now ?? DateTime.now());
  return !onlyNew || out == null || out > entry.progress;
}

/// Sorts [items], which come with the last changed one first.
List<ListItem> inOrder(
  ListOrder order,
  Iterable<ListItem> items,
  String Function(CatalogMedia media) nameOf,
) {
  int byName(ListItem a, ListItem b) =>
      nameOf(a.media).toLowerCase().compareTo(nameOf(b.media).toLowerCase());
  // Those without a known end come last.
  int left(ListItem item) => item.media.unitCount == null
      ? -1
      : item.media.unitCount! - item.entry.progress;
  final sorted = items.toList();
  switch (order) {
    case ListOrder.changed:
      break;
    case ListOrder.title:
      sorted.sort(byName);
    case ListOrder.score:
      sorted.sort((a, b) {
        final score = b.entry.score.compareTo(a.entry.score);
        return score != 0 ? score : byName(a, b);
      });
    case ListOrder.unseen:
      sorted.sort((a, b) {
        final unseen = left(b).compareTo(left(a));
        return unseen != 0 ? unseen : byName(a, b);
      });
  }
  return sorted;
}
