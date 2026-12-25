import 'package:material_ui/material_ui.dart';

/// 1:05 or 1:02:05.
String formatDuration(Duration value) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = value.inMinutes % 60;
  final seconds = two(value.inSeconds % 60);
  return value.inHours > 0
      ? '${value.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

/// Today, Yesterday, or a date.
String formatDay(BuildContext context, DateTime date) {
  final now = DateTime.now();
  // Counted in UTC so that a clock change cannot make a day 23 hours long.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  return switch (days) {
    0 => 'Today',
    1 => 'Yesterday',
    _ => MaterialLocalizations.of(context).formatShortDate(date),
  };
}

/// "in 3 days", "in 5 hours" or "any moment now".
String formatUntil(DateTime date) {
  final left = date.difference(DateTime.now());
  String count(int n, String unit) => 'in $n $unit${n == 1 ? '' : 's'}';
  if (left.inDays > 0) return count(left.inDays, 'day');
  if (left.inHours > 0) return count(left.inHours, 'hour');
  if (left.inMinutes > 0) return count(left.inMinutes, 'minute');
  return 'any moment now';
}

/// "Today at 18:30", "Tomorrow at 18:30" or "Sat, 2 Jan at 18:30".
String formatMoment(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final now = DateTime.now();
  final days = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final words = MaterialLocalizations.of(context);
  final day = switch (days) {
    -1 => 'Yesterday',
    0 => 'Today',
    1 => 'Tomorrow',
    _ => words.formatMediumDate(local),
  };
  final time = words.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '$day at $time';
}

/// "964", "12.8K", "511K" or "1.2M".
String formatCount(int count) {
  if (count < 1000) return '$count';
  final (value, unit) = count < 999500
      ? (count / 1000, 'K')
      : (count / 1000000, 'M');
  final digits = value < 99.95 ? value.toStringAsFixed(1) : '${value.round()}';
  return '${digits.replaceFirst('.0', '')}$unit';
}

/// "640 KB", "12 MB" or "1.4 GB".
String formatBytes(int bytes) {
  const mega = 1000 * 1000;
  if (bytes >= 1000 * mega) {
    return '${(bytes / (1000 * mega)).toStringAsFixed(1)} GB';
  }
  if (bytes >= mega) return '${(bytes / mega).round()} MB';
  return '${(bytes / 1000).round()} KB';
}
