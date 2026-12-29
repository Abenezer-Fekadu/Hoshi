import 'media.dart';

/// [units] with the first one first, whichever way round the site lists them.
///
/// Most sites put the newest at the top, and it is easy to forget to turn that
/// around in an extension. Everything after that would go backwards: the next
/// chapter, and downloads.
List<MediaUnit> inReadingOrder(List<MediaUnit> given) {
  final units = _withNumbers(given);
  final ordered = _goesDown(units) ? units.reversed.toList() : units;
  final numbers = {for (final unit in units) unit.number};
  // Seasons and groups repeat numbers, and only the site knows where the ones
  // without a number belong.
  if (numbers.contains(null) || numbers.length < units.length) return ordered;
  return [...ordered]..sort((a, b) => a.number!.compareTo(b.number!));
}

/// Reads the numbers from the names, "Ch.077", for an extension that gives none.
/// One that gives some knows why the others have none.
List<MediaUnit> _withNumbers(List<MediaUnit> units) =>
    units.any((unit) => unit.number != null)
    ? units
    : [
        for (final unit in units)
          switch (numberIn(unit.title)) {
            null => unit,
            final number => unit.withNumber(number),
          },
      ];

final _extra = RegExp(
  r'\b(special|extra|bonus|omake|ova|side story|preview|notice)',
  caseSensitive: false,
);
final _named = RegExp(
  r'(?:^|[^a-z])(?:chapter|episode|chap|ch|ep|e|cap[ií]tulo|cap|episodio|folge|'
  r'kapitel|chapitre|épisode|第|#)[\s.:_-]*(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _bare = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*(?:$|[.:–-]\s)');

/// 77 in "Ch.077" and in "77 - The gate", and nothing where it could be
/// about something else.
double? numberIn(String title) {
  if (_extra.hasMatch(title)) return null;
  final match = _named.firstMatch(title) ?? _bare.firstMatch(title);
  return match == null ? null : double.parse(match[1]!);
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
