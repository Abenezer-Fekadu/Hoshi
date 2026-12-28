import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/tracking/tracked.dart';

/// Where somebody is in [units]: whatever was opened last or, when that is
/// finished, the first one after it that is not. The end when nothing is left,
/// and the beginning when nothing was opened.
int placeIn(
  List<MediaUnit> units,
  Map<String, UnitProgress> progress, {
  Tracked tracked = nothingTracked,
}) {
  bool finished(MediaUnit unit) => isFinished(unit, progress[unit.id], tracked);
  final opened = progress.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final last = units.indexWhere((u) => u.id == opened.firstOrNull?.unitId);
  if (last >= 0 && !finished(units[last])) return last;
  // The list may be further along than this device.
  final listed = units.lastIndexWhere((u) => isFinished(u, null, tracked));
  final from = last > listed ? last : listed;
  final next = units.indexWhere((unit) => !finished(unit), from + 1);
  return from < 0
      ? 0
      : next < 0
      ? units.length
      : next;
}

/// What to offer on the large button of a title.
({MediaUnit unit, String label})? nextUnit(
  MediaType type,
  List<MediaUnit> units,
  Map<String, UnitProgress> progress, {
  Tracked tracked = nothingTracked,
}) {
  if (units.isEmpty) return null;
  final place = placeIn(units, progress, tracked: tracked);
  if (place == units.length) return (unit: units.first, label: 'Start again');
  final next = units[place];
  final open = progress[next.id];
  if (open == null &&
      !units.take(place).any((u) => isFinished(u, progress[u.id], tracked))) {
    final verb = type == MediaType.manga ? 'reading' : 'watching';
    return (unit: next, label: 'Start $verb');
  }
  final latest = progress.values.every(
    (other) => open != null && !other.updatedAt.isAfter(open.updatedAt),
  );
  if (open != null && latest) return (unit: next, label: 'Continue');
  final verb = open != null ? 'Continue' : 'Next';
  return (unit: next, label: '$verb: ${next.title}');
}
