import 'package:tracker_api/tracker_api.dart';

import '../preferences/preferences.dart';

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
