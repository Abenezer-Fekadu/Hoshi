import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../library_repository.dart';
import '../local/local_source.dart';
import '../preferences/preferences.dart';
import '../sources/source_providers.dart';

/// Looks for new episodes and chapters.
///
/// The catalogue knows when anime on the person's list are broadcast. For manga
/// nobody does, so the extensions are asked for those, as well as for titles
/// that are saved on this device without being on a list.
class ReleaseCheck {
  ReleaseCheck({
    required this._db,
    required this._catalogue,
    required this._sourceOf,
    required this._preferences,
    this._types,
    this._now = DateTime.now,
  });

  /// Titles at extensions for one check. Those that waited longest go first.
  static const most = 60;
  static const _patience = Duration(seconds: 40);

  final AppDatabase _db;
  final Catalogue _catalogue;
  final Future<MediaSource> Function(String id) _sourceOf;
  final AppPreferences _preferences;
  final DateTime Function() _now;

  /// What to look for, if not what the person wants to be told about.
  final Set<MediaType>? _types;

  /// How many could not be looked at in the last run.
  int failed = 0;

  /// How far back the first look at a title goes.
  static const _past = Duration(days: 14);

  bool _wants(MediaType type) =>
      _types?.contains(type) ?? _preferences.get(Settings.notify(type));

  /// Returns what is new. Stops asking extensions after [within].
  Future<List<NewUnit>> run({
    Duration within = const Duration(minutes: 8),
  }) async {
    failed = 0;
    final until = _now().add(within);
    final planned = _preferences.get(Settings.notifyPlanned);
    final follows = [
      for (final follow in await _db.select(_db.follows).get())
        if (_wants(follow.type) && (planned || !follow.planned)) follow,
    ];
    final found = <NewUnit>[
      ...await _broadcasts([
        for (final follow in follows)
          if (follow.type == MediaType.anime) follow.anilistId,
      ]),
    ];
    for (final title in await _toAsk(follows)) {
      if (_now().isAfter(until)) break;
      try {
        final source = await _sourceOf(title.key.sourceId).timeout(_patience);
        final details = await source
            .details(title.key.entryId, title.key.type)
            .timeout(_patience);
        if (await _compare(title, details) case final release?) {
          found.add(release);
        }
      } on Object catch (error) {
        // One site that is down should not keep the others from being asked.
        failed++;
        debugPrint('Not checked for releases, ${title.name}: $error');
      }
    }
    return found;
  }

  // Broadcasts

  Future<List<NewUnit>> _broadcasts(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final List<CatalogMedia> all;
    try {
      all = await _catalogue.byIds(MediaType.anime, ids);
    } on TrackerException catch (error) {
      failed++;
      debugPrint('Broadcasts not checked: $error');
      return const [];
    }
    final language = _preferences.get(Settings.titleLanguage);
    final past = await _lately(ids);
    return [
      for (final media in all)
        if (media.releasedAt(_now()) case final aired?)
          ?await _mark(
            sourceId: catalogueId,
            entryId: '${media.ids.anilist}',
            highest: aired.toDouble(),
            count: aired,
            past: _byDay(
              {
                for (final Airing(:episode, :at)
                    in past[media.ids.anilist] ?? const <Airing>[])
                  episode.toDouble(): at,
              },
              (label, at) => ReleasesCompanion.insert(
                type: MediaType.anime,
                sourceId: catalogueId,
                entryId: '${media.ids.anilist}',
                name: media.titles.of(language),
                coverUrl: Value(media.cover?.url.toString()),
                label: label,
                foundAt: at,
                seen: const Value(true),
              ),
              MediaType.anime,
            ),
            release: (before) => ReleasesCompanion.insert(
              type: MediaType.anime,
              sourceId: catalogueId,
              entryId: '${media.ids.anilist}',
              name: media.titles.of(language),
              coverUrl: Value(media.cover?.url.toString()),
              label: rangeLabel(
                MediaType.anime,
                before.highest + 1,
                aired.toDouble(),
              ),
              foundAt: _now(),
            ),
          ),
    ];
  }

  /// What was broadcast of titles that were never looked at.
  Future<Map<int, List<Airing>>> _lately(List<int> ids) async {
    final known = {
      for (final mark in await (_db.select(
        _db.releaseMarks,
      )..where((t) => t.sourceId.equals(catalogueId))).get())
        mark.entryId,
    };
    final fresh = [
      for (final id in ids)
        if (!known.contains('$id')) id,
    ];
    if (fresh.isEmpty) return const {};
    try {
      final now = _now();
      final past = <int, List<Airing>>{};
      for (final airing in await _catalogue.airing(
        now.subtract(_past),
        now,
        only: fresh,
      )) {
        (past[airing.media.ids.anilist] ??= []).add(airing);
      }
      return past;
    } on TrackerException catch (error) {
      // Only for a fuller page. What is new from now on is found anyway.
      debugPrint('Broadcasts of the last days are not known: $error');
      return const {};
    }
  }

  /// One release for each day on which something came out.
  static List<ReleasesCompanion> _byDay(
    Map<double, DateTime> units,
    ReleasesCompanion Function(String label, DateTime at) release,
    MediaType type,
  ) {
    final days = <DateTime, List<MapEntry<double, DateTime>>>{};
    for (final unit in units.entries) {
      final at = unit.value.toLocal();
      (days[DateTime(at.year, at.month, at.day)] ??= []).add(unit);
    }
    return [
      for (final day in days.values)
        release(
          rangeLabel(
            type,
            day.map((unit) => unit.key).reduce((a, b) => a < b ? a : b),
            day.map((unit) => unit.key).reduce((a, b) => a > b ? a : b),
          ),
          day.map((unit) => unit.value).reduce((a, b) => a.isAfter(b) ? a : b),
        ),
    ];
  }

  // At extensions

  Future<List<_Title>> _toAsk(List<Follow> follows) async {
    final followed = {
      for (final follow in follows) (follow.type, follow.anilistId): follow,
    };
    final titles = <TitleKey, _Title>{};
    final links = await (_db.select(
      _db.links,
    )..orderBy([(t) => OrderingTerm.desc(t.chosenAt)])).get();
    final linkOf = <(String, String), TitleLink>{
      for (final link in links) (link.sourceId, link.entryId): link,
    };
    final done = <(MediaType, int)>{};
    for (final link in links) {
      final follow = followed[(link.type, link.anilistId)];
      if (follow == null ||
          link.type == MediaType.anime ||
          link.sourceId == localSourceId ||
          !done.add((link.type, link.anilistId))) {
        continue;
      }
      final key = (
        sourceId: link.sourceId,
        entryId: link.entryId,
        type: link.type,
      );
      titles[key] = _Title(key, follow.name);
    }
    if (_preferences.get(Settings.notifySaved)) {
      // A saved title can also be on the list without Hoshi having linked them.
      String plain(String name) => name.trim().toLowerCase();
      final covered = {
        for (final follow in follows)
          if (follow.type == MediaType.anime) (follow.type, plain(follow.name)),
        for (final title in titles.values) (title.key.type, plain(title.name)),
      };
      final saved = await (_db.select(
        _db.titles,
      )..where((t) => t.savedAt.isNotNull())).get();
      for (final title in saved) {
        final link = linkOf[(title.sourceId, title.entryId)];
        if (!_wants(title.type) ||
            title.sourceId == localSourceId ||
            // Titles of the catalogue itself have no chapters to look at.
            title.sourceId == catalogueId ||
            (link != null &&
                followed.containsKey((link.type, link.anilistId))) ||
            covered.contains((title.type, plain(title.name)))) {
          continue;
        }
        titles[title.key] = _Title(title.key, title.name);
      }
    }
    final marks = {
      for (final mark in await _db.select(_db.releaseMarks).get())
        (mark.sourceId, mark.entryId): mark.checkedAt,
    };
    final never = DateTime.fromMillisecondsSinceEpoch(0);
    DateTime checked(_Title title) =>
        marks[(title.key.sourceId, title.key.entryId)] ?? never;
    final all = titles.values.toList()
      ..sort((a, b) => checked(a).compareTo(checked(b)));
    return all.take(most).toList();
  }

  Future<NewUnit?> _compare(_Title title, MediaDetails details) {
    final key = title.key;
    final units = details.units;
    final highest = units.fold<double>(0, (max, unit) {
      final number = (unit.number ?? 0).toDouble();
      return number > max ? number : max;
    });
    final now = _now();
    final cover = details.entry.cover;
    return _mark(
      sourceId: key.sourceId,
      entryId: key.entryId,
      highest: highest,
      count: units.length,
      past: _byDay(
        {
          for (final unit in units)
            if ((unit.number, unit.publishedAt) case (final number?, final at?)
                when at.isAfter(now.subtract(_past)) && !at.isAfter(now))
              number.toDouble(): at,
        },
        (label, at) => ReleasesCompanion.insert(
          type: key.type,
          sourceId: key.sourceId,
          entryId: key.entryId,
          name: details.entry.title,
          coverUrl: Value(cover?.url.toString()),
          coverHeaders: Value(jsonEncode(cover?.headers ?? const {})),
          label: label,
          foundAt: at,
          seen: const Value(true),
        ),
        key.type,
      ),
      release: (before) {
        final numbers = [
          for (final unit in units)
            if ((unit.number ?? 0) > before.highest) unit.number!.toDouble(),
        ];
        return ReleasesCompanion.insert(
          type: key.type,
          sourceId: key.sourceId,
          entryId: key.entryId,
          name: details.entry.title,
          coverUrl: Value(cover?.url.toString()),
          coverHeaders: Value(jsonEncode(cover?.headers ?? const {})),
          label: numbers.isEmpty
              ? units.last.title
              : rangeLabel(
                  key.type,
                  numbers.reduce((a, b) => a < b ? a : b),
                  highest,
                ),
          foundAt: _now(),
        );
      },
    );
  }

  /// Writes down how far a title is. That it is new comes from the same
  /// transaction, so that two checks at once cannot both announce it.
  ///
  /// The first look at a title takes note, and writes down what came out in the
  /// [past] days as something that is not new. Numbers decide where there are
  /// any: a site that adds another version of an old chapter has nothing new.
  Future<NewUnit?> _mark({
    required String sourceId,
    required String entryId,
    required double highest,
    required int count,
    required List<ReleasesCompanion> past,
    required ReleasesCompanion Function(ReleaseMark before) release,
  }) => _db.transaction(() async {
    final before =
        await (_db.select(_db.releaseMarks)..where(
              (t) => t.sourceId.equals(sourceId) & t.entryId.equals(entryId),
            ))
            .getSingleOrNull();
    // A site that shows nothing for a while would announce all of it again.
    if (before != null && count == 0) return null;
    final isNew =
        before != null &&
        (highest > 0 ? highest > before.highest : count > before.count);
    await _db
        .into(_db.releaseMarks)
        .insertOnConflictUpdate(
          ReleaseMarksCompanion.insert(
            sourceId: sourceId,
            entryId: entryId,
            highest: before != null && before.highest > highest
                ? before.highest
                : highest,
            count: count,
            checkedAt: _now(),
          ),
        );
    if (before == null) {
      for (final one in past) {
        await _db.into(_db.releases).insert(one);
      }
    }
    if (!isNew) return null;
    return _db.into(_db.releases).insertReturning(release(before));
  });
}

class _Title {
  const _Title(this.key, this.name);

  final TitleKey key;
  final String name;
}

/// "Episode 5" or "Chapters 11 to 13".
String rangeLabel(MediaType type, double from, double to) {
  final word = type == MediaType.anime ? 'Episode' : 'Chapter';
  String plain(double n) => n == n.roundToDouble() ? '${n.round()}' : '$n';
  return from >= to
      ? '$word ${plain(to)}'
      : '${word}s ${plain(from)} to ${plain(to)}';
}

extension NewUnitX on NewUnit {
  TitleKey get key => (sourceId: sourceId, entryId: entryId, type: type);

  RemoteFile? get cover => coverUrl == null
      ? null
      : RemoteFile(
          Uri.parse(coverUrl!),
          headers: (jsonDecode(coverHeaders) as Map).cast<String, String>(),
        );
}
