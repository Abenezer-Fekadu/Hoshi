import 'package:source_api/source_api.dart';

/// Finds a catalogue title, known by [names], at a source. Null when nothing
/// there is close enough to be sure.
Future<MediaEntry?> findAtSource(
  MediaSource source,
  MediaType type,
  List<String> names,
) async {
  MediaEntry? best;
  var bestScore = 0.0;
  // The first names are the common ones. Trying all of them would keep both
  // the person and the site busy.
  for (final query in names.take(3)) {
    final page = await source.search(query, type, 1);
    for (final entry in page.entries) {
      final score = names
          .map((name) => similarity(name, entry.title))
          .fold(0.0, (a, b) => a > b ? a : b);
      if (score > bestScore) (best, bestScore) = (entry, score);
    }
    if (bestScore == 1) break;
  }
  return bestScore >= .8 ? best : null;
}

/// From 0 for nothing in common to 1 for the same name, ignoring case and
/// punctuation.
double similarity(String a, String b) {
  final x = _simplify(a), y = _simplify(b);
  if (x.isEmpty || y.isEmpty) return 0;
  if (x == y) return 1;
  // "Title 2" is one character away from "Title 3" and another season.
  if (_numbers(x) != _numbers(y)) return 0;
  // One with a word more is another work: "Moon Story" is not "Red Moon Story".
  final words = _words(x), otherWords = _words(y);
  if (words.length != otherWords.length &&
      (words.containsAll(otherWords) || otherWords.containsAll(words))) {
    return 0;
  }
  final pairs = _pairs(x), others = _pairs(y);
  final total = pairs.length + others.length;
  if (total == 0) return 0;
  var shared = 0;
  for (final pair in pairs) {
    if (others.remove(pair)) shared++;
  }
  return 2 * shared / total;
}

String _simplify(String text) => text
    .toLowerCase()
    .replaceAllMapped(
      RegExp(r'\b(\d+)(?:st|nd|rd|th) season\b'),
      (match) => 'season ${match[1]}',
    )
    .replaceAll(RegExp("['’`]"), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

String _numbers(String text) =>
    RegExp(r'\d+').allMatches(text).map((m) => m[0]).join(' ');

/// Without those that some sites add and others leave out.
Set<String> _words(String text) => text.split(' ').toSet().difference(const {
  'the',
  'a',
  'an',
  'and',
  'tv',
  'manga',
  'official',
});

List<String> _pairs(String text) => [
  for (final word in text.split(' '))
    if (word.length == 1)
      word
    else
      for (var i = 0; i < word.length - 1; i++) word.substring(i, i + 2),
];
