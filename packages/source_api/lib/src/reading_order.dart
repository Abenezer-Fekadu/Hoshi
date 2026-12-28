import 'media.dart';

/// [units] with the first one first, whichever way round the site lists them.
///
/// Most sites put the newest at the top, and it is easy to forget to turn that
/// around in an extension. Everything after that would go backwards: the next
/// chapter, and downloads.
List<MediaUnit> inReadingOrder(List<MediaUnit> units) {
  final ordered = _goesDown(units) ? units.reversed.toList() : units;
  final numbers = {for (final unit in units) unit.number};
  // Seasons and groups repeat numbers, and only the site knows where the ones
  // without a number belong.
  if (numbers.contains(null) || numbers.length < units.length) return ordered;
  return [...ordered]..sort((a, b) => a.number!.compareTo(b.number!));
}

/// Judges by the numbers, or by the dates where there are none.
bool _goesDown(List<MediaUnit> units) {
  int steps(Comparable<Object>? Function(MediaUnit unit) valueOf) {
    final values = units.map(valueOf).nonNulls.toList();
    var sum = 0;
    for (var i = 1; i < values.length; i++) {
      sum += values[i].compareTo(values[i - 1]).sign;
    }
    return sum;
  }

  final byNumber = steps((unit) => unit.number as Comparable<Object>?);
  if (byNumber != 0) return byNumber < 0;
  return steps((unit) => unit.publishedAt as Comparable<Object>?) < 0;
}
