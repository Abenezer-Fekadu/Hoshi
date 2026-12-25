import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/tracking/tracked.dart';

/// What the person wants to see of a list of episodes or chapters.
typedef UnitFilter = ({bool unfinished, bool bookmarked, bool downloaded});

const UnitFilter everything = (
  unfinished: false,
  bookmarked: false,
  downloaded: false,
);

/// The units that pass every part of [filter].
List<MediaUnit> filterUnits(
  List<MediaUnit> units,
  UnitFilter filter, {
  required Map<String, UnitProgress> progress,
  required Set<String> bookmarks,
  required Map<String, Download> downloads,
  Tracked tracked = nothingTracked,
}) => [
  for (final unit in units)
    if (!(filter.unfinished && isFinished(unit, progress[unit.id], tracked)) &&
        !(filter.bookmarked && !bookmarks.contains(unit.id)) &&
        !(filter.downloaded && downloads[unit.id]?.state != DownloadState.done))
      unit,
];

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
