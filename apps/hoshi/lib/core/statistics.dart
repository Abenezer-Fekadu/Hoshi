import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'providers.dart';

/// What the person's list says about them.
class ListStatistics {
  ListStatistics._({
    required this.titles,
    required this.units,
    required this.volumes,
    required this.minutes,
    required this.byStatus,
    required this.genres,
    required this.scores,
    required this.meanScore,
    required this.aboveOthers,
    required this.unitsLeft,
  });

  factory ListStatistics.of(List<ListItem> items) {
    var units = 0, volumes = 0, minutes = 0, unitsLeft = 0;
    final byStatus = {for (final status in ListStatus.values) status: 0};
    final genres = <String, int>{};
    final scores = List.filled(10, 0);
    final given = <int>[];
    final differences = <int>[];
    for (final ListItem(:media, :entry) in items) {
      byStatus[entry.status] = byStatus[entry.status]! + 1;
      final seen = entry.progress + entry.repeats * (media.unitCount ?? 0);
      units += seen;
      volumes += entry.volumes;
      minutes += seen * (media.minutesPerUnit ?? 0);
      if (entry.status == ListStatus.current) {
        final left = (media.unitCount ?? 0) - entry.progress;
        if (left > 0) unitsLeft += left;
      }
      if (entry.status != ListStatus.planning) {
        for (final genre in media.genres) {
          genres[genre] = (genres[genre] ?? 0) + 1;
        }
      }
      if (entry.score > 0) {
        given.add(entry.score);
        scores[((entry.score / 10).round() - 1).clamp(0, 9)]++;
        if (media.score case final others?) {
          differences.add(entry.score - others);
        }
      }
    }
    double? mean(List<int> values) => values.isEmpty
        ? null
        : values.reduce((a, b) => a + b) / values.length / 10;
    return ListStatistics._(
      titles: items.length,
      units: units,
      volumes: volumes,
      minutes: minutes,
      byStatus: byStatus,
      genres: (genres.entries.toList()
        ..sort((a, b) {
          final count = b.value.compareTo(a.value);
          return count != 0 ? count : a.key.compareTo(b.key);
        })),
      scores: scores,
      meanScore: mean(given),
      // With fewer than this it would say little.
      aboveOthers: differences.length < 3 ? null : mean(differences),
      unitsLeft: unitsLeft,
    );
  }

  final int titles;

  /// Episodes or chapters, counting every time they were seen.
  final int units;
  final int volumes;
  final int minutes;
  final Map<ListStatus, int> byStatus;

  /// Of what was started, the most common first.
  final List<MapEntry<String, int>> genres;

  /// How often each score from 1 to 10 was given.
  final List<int> scores;

  /// Out of 10, as is everything below.
  final double? meanScore;
  final double? aboveOthers;

  /// In what the person is in the middle of.
  final int unitsLeft;

  int get started => titles - byStatus[ListStatus.planning]!;
}

/// Something watched or read on this device, on the day it was last open.
typedef Activity = ({DateTime day, bool finished});

/// What was watched and read on this device.
class ActivityStatistics {
  ActivityStatistics(Iterable<Activity> activity, DateTime now)
    : today = _day(now) {
    for (final (:day, :finished) in activity) {
      if (finished) finishedUnits++;
      // Cleared from the history: finished, but nobody knows when.
      if (day.millisecondsSinceEpoch == 0) continue;
      byDay[_day(day)] = (byDay[_day(day)] ?? 0) + 1;
    }
  }

  final DateTime today;

  /// Units by day. The days are in UTC, so that all are equally long.
  final byDay = <DateTime, int>{};
  var finishedUnits = 0;

  static DateTime _day(DateTime time) =>
      DateTime.utc(time.year, time.month, time.day);

  /// Days in a row up to today. Today still counts as possible.
  int get streak {
    var day = byDay.containsKey(today)
        ? today
        : today.subtract(const Duration(days: 1));
    var length = 0;
    while (byDay.containsKey(day)) {
      length++;
      day = day.subtract(const Duration(days: 1));
    }
    return length;
  }

  /// From 1 for Monday, or null while there is too little to tell.
  int? get busiestWeekday {
    final counts = List.filled(8, 0);
    for (final MapEntry(key: day, value: count) in byDay.entries) {
      counts[day.weekday] += count;
    }
    final all = counts.reduce((a, b) => a + b);
    if (all < 10) return null;
    var best = 1;
    for (var day = 2; day <= 7; day++) {
      if (counts[day] > counts[best]) best = day;
    }
    return best;
  }
}

final activityProvider = StreamProvider.autoDispose
    .family<ActivityStatistics, MediaType>((ref, type) {
      final db = ref.watch(databaseProvider);
      final query =
          db.selectOnly(db.progress).join([
              innerJoin(
                db.titles,
                db.titles.sourceId.equalsExp(db.progress.sourceId) &
                    db.titles.entryId.equalsExp(db.progress.entryId),
                useColumns: false,
              ),
            ])
            ..addColumns([db.progress.updatedAt, db.progress.completed])
            ..where(db.titles.type.equalsValue(type));
      return query.watch().map(
        (rows) => ActivityStatistics([
          for (final row in rows)
            (
              day: row.read(db.progress.updatedAt)!,
              finished: row.read(db.progress.completed)!,
            ),
        ], DateTime.now()),
      );
    });

/// "3 d 4 h", "5 h 44 min" or "20 min".
String formatMinutes(int minutes) {
  final (days, hours, rest) = (
    minutes ~/ 1440,
    minutes ~/ 60 % 24,
    minutes % 60,
  );
  if (days > 0) return hours == 0 ? '$days d' : '$days d $hours h';
  if (hours > 0) return rest == 0 ? '$hours h' : '$hours h $rest min';
  return '$rest min';
}
