/// The day in [value], as far as it says one.
///
/// Sites write dates in many ways, and an extension should be able to hand
/// over what is on the page: "2026-04-30", "Apr 30, 2026", "30 April 2026",
/// "3 days ago", "yesterday", or a number of seconds or milliseconds since
/// 1970. Null for anything else, also for days that exist nowhere. Of
/// "04/05/2026" nobody can tell which is the month, so that is null too unless
/// one of the numbers is too large for a month.
DateTime? readDate(Object? value, {DateTime? now}) {
  if (value is num) return _since1970(value);
  if (value is! String) return null;
  final text = value.trim().toLowerCase();
  if (text.isEmpty) return null;
  final exact = DateTime.tryParse(text.toUpperCase());
  if (exact != null && !RegExp(r'^\d+$').hasMatch(text)) return exact;
  if (RegExp(r'^\d{10}(\d{3})?$').hasMatch(text)) {
    return _since1970(int.parse(text));
  }
  final today = now ?? DateTime.now();
  if (RegExp(r'^(today|just now|new)\b').hasMatch(text)) return today;
  if (text.startsWith('yesterday')) {
    return today.subtract(const Duration(days: 1));
  }
  if (_ago.firstMatch(text) case final match?) {
    final count = int.tryParse(match[1]!) ?? 1;
    return switch (match[2]!) {
      'sec' => today.subtract(Duration(seconds: count)),
      'min' => today.subtract(Duration(minutes: count)),
      'hour' || 'hr' => today.subtract(Duration(hours: count)),
      'day' => today.subtract(Duration(days: count)),
      'week' => today.subtract(Duration(days: count * 7)),
      'month' => _day(today.year, today.month - count, today.day, true),
      _ => _day(today.year - count, today.month, today.day, true),
    };
  }
  if (_monthFirst.firstMatch(text) case final match?) {
    return _named(match[1]!, match[2]!, match[3]!);
  }
  if (_dayFirst.firstMatch(text) case final match?) {
    return _named(match[2]!, match[1]!, match[3]!);
  }
  if (_numbers.firstMatch(text) case final match?) {
    final a = int.parse(match[1]!), b = int.parse(match[3]!);
    final year = int.parse(match[4]!);
    // With points the day always comes first.
    if (match[2] == '.' || a > 12) return _day(year, b, a);
    return b > 12 ? _day(year, a, b) : null;
  }
  return null;
}

final _ago = RegExp(
  r'^(?:about |over )?(\d+|an?) ?(sec|min|hour|hr|day|week|month|year)[a-z]* ago',
);
final _monthFirst = RegExp(
  r'^([a-z]{3,9})\.? (\d{1,2})(?:st|nd|rd|th)?,? ?(\d{4})\b',
);
final _dayFirst = RegExp(
  r'^(\d{1,2})(?:st|nd|rd|th)?[ -]([a-z]{3,9})\.?,?[ -](\d{4})\b',
);
final _numbers = RegExp(r'^(\d{1,2})([./-])(\d{1,2})[./-](\d{4})\b');

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

DateTime? _named(String month, String day, String year) => _day(
  int.parse(year),
  _months.indexOf(month.substring(0, 3)) + 1,
  int.parse(day),
);

/// With [nearest], a day that the month does not have is its last one.
DateTime? _day(int year, int month, int day, [bool nearest = false]) {
  if (nearest) {
    final last = DateTime(year, month + 1, 0);
    return day > last.day ? last : DateTime(year, month, day);
  }
  final date = DateTime(year, month, day);
  return date.month == month && date.day == day ? date : null;
}

DateTime? _since1970(num value) {
  if (value < 1e8 || value > 1e14) return null;
  return DateTime.fromMillisecondsSinceEpoch(
    (value < 1e11 ? value * 1000 : value).round(),
  );
}
