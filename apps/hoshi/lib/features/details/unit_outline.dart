import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/tracking/tracked.dart';
import '../settings/settings_widgets.dart' show plainNumber;
import 'next_unit.dart';
import 'unit_view.dart';

/// The units that [view] shows, in its order.
List<MediaUnit> arrangeUnits(
  List<MediaUnit> units,
  UnitView view, {
  required Map<String, UnitProgress> progress,
  required Set<String> bookmarks,
  required Map<String, Download> downloads,
  Tracked tracked = nothingTracked,
}) {
  final shown = [
    for (final unit in units)
      if (view.finished.allows(isFinished(unit, progress[unit.id], tracked)) &&
          view.bookmarked.allows(bookmarks.contains(unit.id)) &&
          view.downloaded.allows(
            downloads[unit.id]?.state == DownloadState.done,
          ))
        unit,
  ];
  Comparable<Object>? by(MediaUnit unit) => switch (view.sort) {
    UnitSort.source => null,
    UnitSort.number => unit.number as Comparable<Object>?,
    UnitSort.date => unit.publishedAt as Comparable<Object>?,
    UnitSort.name => unit.title.toLowerCase(),
  };
  if (view.sort != UnitSort.source) {
    // Those that say nothing about it keep the order of the source, at the end.
    final order = {for (final (index, unit) in units.indexed) unit.id: index};
    shown.sort((a, b) {
      final (first, second) = (by(a), by(b));
      final result = first == null || second == null
          ? (first == null ? 1 : 0) - (second == null ? 1 : 0)
          : first.compareTo(second);
      return result != 0 ? result : order[a.id]!.compareTo(order[b.id]!);
    });
  }
  return view.newestFirst ? shown.reversed.toList() : shown;
}

/// What to download when somebody asks for the [most] next ones of [units]:
/// from their place on, without those that are there or were finished.
/// [downloads] has what is on this device or on its way.
///
/// A chapter that several groups translated is taken once.
List<MediaUnit> unitsToDownload(
  List<MediaUnit> units, {
  required Map<String, UnitProgress> progress,
  required Map<String, Download> downloads,
  Tracked tracked = nothingTracked,
  int? most,
  bool duplicates = true,
}) {
  final place = placeIn(units, progress, tracked: tracked);
  final numbers = {
    for (final unit in units)
      if (downloads.containsKey(unit.id)) unit.number,
  };
  final wanted = [
    for (final unit in units.skip(place))
      if (!downloads.containsKey(unit.id) &&
          !isFinished(unit, progress[unit.id], tracked) &&
          (duplicates || unit.number == null || numbers.add(unit.number)))
        unit,
  ];
  return most == null ? wanted : wanted.take(most).toList();
}

/// "Chapter 6 to 10", or the title of a single one.
String spanOf(MediaType type, List<MediaUnit> units) {
  if (units.length == 1) return units.single.title;
  final (first, last) = (units.first, units.last);
  if (first.number == null || last.number == null) {
    return '${first.title} to ${last.title}';
  }
  final word = type == MediaType.manga ? 'Chapter' : 'Episode';
  return '$word ${plainNumber(first.number!)} to ${plainNumber(last.number!)}';
}

/// The rows for [units], which are in the order of [view].
List<UnitRow> rowsOf(MediaType type, List<MediaUnit> units, UnitView view) {
  // Between the ones that a filter leaves, every number seems to be missing,
  // and by date or name they do not follow each other.
  if (!view.missing ||
      view.isFiltered ||
      (view.sort != UnitSort.source && view.sort != UnitSort.number)) {
    return [for (final unit in units) UnitItem(unit)];
  }
  return view.newestFirst
      ? withMissing(type, units.reversed.toList()).reversed.toList()
      : withMissing(type, units);
}

/// A row of the list: something to open, or what the site does not have.
sealed class UnitRow {
  const UnitRow();
}

class UnitItem extends UnitRow {
  const UnitItem(this.unit);

  final MediaUnit unit;
}

class MissingUnits extends UnitRow {
  const MissingUnits(this.from, this.to);

  final int from;
  final int to;

  int get count => to - from + 1;

  /// "Chapter 4 is missing" or "Chapters 4 to 9 are missing".
  String label(MediaType type) {
    final word = type == MediaType.manga ? 'Chapter' : 'Episode';
    return count == 1
        ? '$word $from is missing'
        : '${word}s $from to $to are missing';
  }
}

/// [units] with the numbers that were skipped between them.
///
/// Several versions of one chapter and halves such as 10.5 are no gap, and
/// where numbers start again, as they do in each volume or season, there is
/// nothing to say. A first number above 1 is a gap for manga only: seasons
/// often count on from the one before.
List<UnitRow> withMissing(MediaType type, List<MediaUnit> units) {
  final rows = <UnitRow>[];
  double? last = type == MediaType.manga ? 0 : null;
  for (final unit in units) {
    final number = unit.number;
    if (number != null) {
      if (last != null) {
        final from = last.floor() + 1;
        final to = number.ceil() - 1;
        if (to >= from) rows.add(MissingUnits(from, to));
      }
      last = number;
    }
    rows.add(UnitItem(unit));
  }
  return rows;
}
