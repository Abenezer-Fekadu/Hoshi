import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/tracking/tracked.dart';

/// What to offer on the large button of a title: whatever was opened last or,
/// when that is finished, the first one after it that is not.
({MediaUnit unit, String label})? nextUnit(
  MediaType type,
  List<MediaUnit> units,
  Map<String, UnitProgress> progress, {
  Tracked tracked = nothingTracked,
}) {
  if (units.isEmpty) return null;
  bool finished(MediaUnit unit) => isFinished(unit, progress[unit.id], tracked);

  final opened = progress.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final last = units.indexWhere((u) => u.id == opened.firstOrNull?.unitId);
  if (last >= 0 && !finished(units[last])) {
    return (unit: units[last], label: 'Continue');
  }
  // The list may be further along than this device.
  final listed = units.lastIndexWhere((u) => isFinished(u, null, tracked));
  final from = last > listed ? last : listed;
  if (from < 0) {
    final verb = type == MediaType.manga ? 'reading' : 'watching';
    return (unit: units.first, label: 'Start $verb');
  }
  final next = units.skip(from + 1).where((u) => !finished(u)).firstOrNull;
  if (next == null) return (unit: units.first, label: 'Start again');
  final verb = progress.containsKey(next.id) ? 'Continue' : 'Next';
  return (unit: next, label: '$verb: ${next.title}');
}
