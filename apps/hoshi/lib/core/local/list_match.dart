import 'dart:async';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart' show ListItem, MediaIds;

import '../preferences/preferences.dart';
import '../providers.dart';
import '../sources/source_providers.dart' show TitleKey;
import '../tracking/links.dart';
import '../tracking/my_list.dart';
import '../tracking/title_match.dart';
import '../tracking/tracked.dart';
import 'local_library.dart';
import 'local_source.dart' show localSourceId;
import 'original_covers.dart' show plainName;

TitleKey _keyOf(String name) =>
    (sourceId: localSourceId, entryId: name, type: MediaType.manga);

final localMatchesProvider = Provider<LocalMatches>(LocalMatches.new);

/// Which title of the person's list each local manga is.
class LocalMatches {
  LocalMatches(this._ref);

  final Ref _ref;

  Set<String> get _refused => _ref
      .read(preferencesProvider)
      .get(Settings.localUnmatched)
      .split('\n')
      .where((name) => name.isNotEmpty)
      .toSet();

  /// Links those that go by the same name on the list. Others are left for the
  /// person, because a wrong match marks the wrong chapters.
  Future<void> match(List<String> names, List<ListItem> list) async {
    final database = _ref.read(databaseProvider);
    final links = await (database.select(
      database.links,
    )..where((t) => t.sourceId.equals(localSourceId))).get();
    final found = matchNames(
      names.toSet()
        ..removeAll(links.map((link) => link.entryId))
        ..removeAll(_refused),
      list,
      taken: {for (final link in links) link.anilistId},
    );
    for (final MapEntry(key: name, value: ids) in found.entries) {
      await _ref.read(linkRepositoryProvider).set(_keyOf(name), ids);
    }
  }

  /// The person says that it is something else. Not matched again by itself.
  Future<void> remove(String name) async {
    await _ref
        .read(preferencesProvider.notifier)
        .set(Settings.localUnmatched, {..._refused, name}.join('\n'));
    await _ref.read(linkRepositoryProvider).remove(_keyOf(name));
  }
}

/// The titles of [list] that [names] of files stand for. Two that fit equally
/// well are no match, and neither is one that is [taken].
Map<String, MediaIds> matchNames(
  Iterable<String> names,
  List<ListItem> list, {
  Set<int> taken = const {},
}) {
  final used = {...taken};
  final found = <String, MediaIds>{};
  for (final name in names) {
    final plain = plainName(name);
    var best = .9;
    MediaIds? match;
    for (final item in list) {
      final score = item.media.titles.all
          .map((title) => similarity(plain, title))
          .fold(0.0, (a, b) => a > b ? a : b);
      if (score < best) continue;
      match = score == best && match != null ? null : item.media.ids;
      best = score;
    }
    if (match != null && used.add(match.anilist)) found[name] = match;
  }
  return found;
}

/// Matches whenever files or the list change. Watched by the pages that show
/// local manga.
final localMatcherProvider = Provider.autoDispose<void>((ref) {
  final names = ref.watch(
    localLibraryProvider.select(
      (library) => library.value?.titles.map((manga) => manga.name).join('\n'),
    ),
  );
  final list = ref.watch(myListProvider(MediaType.manga)).value;
  if (names == null || names.isEmpty || list == null) return;
  unawaited(ref.read(localMatchesProvider).match(names.split('\n'), list));
});

final _finishedProvider = StreamProvider.autoDispose<Set<(String, String)>>((
  ref,
) {
  final database = ref.watch(databaseProvider);
  return (database.select(database.progress)
        ..where((t) => t.sourceId.equals(localSourceId) & t.completed))
      .watch()
      .map((rows) => {for (final row in rows) (row.entryId, row.unitId)});
});

final _linksProvider = StreamProvider.autoDispose<Map<String, int>>((ref) {
  final database = ref.watch(databaseProvider);
  return (database.select(database.links)
        ..where((t) => t.sourceId.equals(localSourceId)))
      .watch()
      .map((rows) => {for (final row in rows) row.entryId: row.anilistId});
});

/// How many chapters of each local manga are read, here or according to the
/// list. Those without any are left out.
final localReadProvider = Provider.autoDispose<Map<String, int>>((ref) {
  final titles = ref.watch(localLibraryProvider).value?.titles ?? const [];
  final finished = ref.watch(_finishedProvider).value ?? const {};
  final links = ref.watch(_linksProvider).value ?? const {};
  final list = {
    for (final ListItem(:media, :entry)
        in ref.watch(myListProvider(MediaType.manga)).value ?? const [])
      media.ids.anilist: entry,
  };
  final counts = <String, int>{};
  for (final manga in titles) {
    final tracked = trackedBy(list[links[manga.name]]);
    final read = manga.units
        .where(
          (unit) =>
              finished.contains((manga.name, unit.id)) ||
              isTracked(unit.number, unit.volume, tracked),
        )
        .length;
    if (read > 0) counts[manga.name] = read;
  }
  return counts;
});
