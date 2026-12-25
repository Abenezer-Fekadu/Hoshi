import 'package:source_api/source_api.dart';

/// When the next chapter may come, judging by the last ones. Null unless they
/// come at regular times and have not stopped.
DateTime? expectedNext(MediaDetails details, {required DateTime now}) {
  if (details.status == PublishStatus.completed ||
      details.status == PublishStatus.hiatus) {
    return null;
  }
  final days = {
    for (final unit in details.units)
      if (unit.publishedAt case final date?)
        DateTime.utc(date.year, date.month, date.day),
  }.toList()..sort();
  if (days.length < 4) return null;
  final recent = days.skip(days.length > 9 ? days.length - 9 : 0).toList();
  final gaps = [
    for (var i = 1; i < recent.length; i++)
      recent[i].difference(recent[i - 1]).inDays,
  ]..sort();
  final usual = gaps[gaps.length ~/ 2];
  // Mostly the same distance, or it would be a guess in the dark.
  final regular = gaps.where((gap) => (gap - usual).abs() <= 1 + usual ~/ 5);
  if (usual > 62 || regular.length * 3 < gaps.length * 2) return null;
  final next = recent.last.add(Duration(days: usual));
  final today = DateTime.utc(now.year, now.month, now.day);
  if (next.add(Duration(days: usual)).isBefore(today)) return null;
  return next.isBefore(today) ? today : next;
}

/// The number after the last whole one. Null where chapters have none.
int? numberAfter(List<MediaUnit> units) {
  var last = 0.0;
  for (final unit in units) {
    if (unit.number case final number? when number > last) last = number;
  }
  return last == 0 ? null : last.floor() + 1;
}
