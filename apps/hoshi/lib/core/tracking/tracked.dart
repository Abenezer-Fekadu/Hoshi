import 'package:source_api/source_api.dart' show MediaUnit;
import 'package:tracker_api/tracker_api.dart' show ListEntry;

import '../database/database.dart';

/// How far somebody is according to their list: episodes or chapters, and
/// volumes.
typedef Tracked = ({int units, int volumes});

const Tracked nothingTracked = (units: 0, volumes: 0);

Tracked trackedBy(ListEntry? entry) =>
    (units: entry?.progress ?? 0, volumes: entry?.volumes ?? 0);

/// Whether a unit is finished, on this device or according to the list.
bool isFinished(MediaUnit unit, UnitProgress? progress, Tracked tracked) =>
    (progress?.completed ?? false) ||
    isTracked(unit.number, unit.volume, tracked);

/// A volume counts by its own number only when it is not a chapter of it.
bool isTracked(double? number, double? volume, Tracked tracked) =>
    number != null
    ? number <= tracked.units
    : volume != null && volume <= tracked.volumes;
