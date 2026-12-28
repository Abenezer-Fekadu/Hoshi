import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart' show catalogueId;
import '../library_repository.dart';
import '../local/local_source.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../sources/source_providers.dart';
import '../tracking/catalogue_providers.dart';
import '../tracking/my_list.dart';
import 'next_chapter.dart';

/// Midnight, [days] days away. Not 24 hours at a time, because the clocks
/// change twice a year.
DateTime dayFrom(DateTime date, [int days = 0]) =>
    DateTime(date.year, date.month, date.day + days);

/// The days to show, seven or a month. [steps] goes back and forth.
({DateTime from, DateTime to}) daysOf(
  CalendarSpan span,
  DateTime now, [
  int steps = 0,
]) {
  if (span == CalendarSpan.month) {
    return (
      from: DateTime(now.year, now.month + steps),
      to: DateTime(now.year, now.month + steps + 1),
    );
  }
  final from = switch (span) {
    CalendarSpan.ahead => dayFrom(now, steps * 7),
    _ => dayFrom(now, steps * 7 + 1 - now.weekday),
  };
  return (from: from, to: dayFrom(from, 7));
}

typedef AiringKey = ({DateTime from, DateTime to, bool mine});

/// Episodes in a span of time. AniList says when they come.
final airingProvider = FutureProvider.autoDispose
    .family<List<Airing>, AiringKey>((ref, key) async {
      List<int>? only;
      if (key.mine) {
        final ids = await ref.watch(
          myListProvider(MediaType.anime).selectAsync(
            (list) => _Ids({
              for (final item in list ?? const <ListItem>[])
                if (_follows(item.entry.status) &&
                    item.media.status != AiringStatus.finished)
                  item.media.ids.anilist,
            }),
          ),
        );
        only = ids.all.toList()..sort();
      }
      final airings = await ref
          .watch(catalogueProvider)
          .airing(key.from, key.to, only: only);
      ref.keepFor(const Duration(minutes: 15));
      return airings;
    });

bool _follows(ListStatus status) => switch (status) {
  ListStatus.current || ListStatus.repeating || ListStatus.planning => true,
  _ => false,
};

/// Comparable, so that marking an episode does not ask for the week again.
@immutable
class _Ids {
  const _Ids(this.all);

  final Set<int> all;

  @override
  bool operator ==(Object other) => other is _Ids && setEquals(all, other.all);

  @override
  int get hashCode => Object.hashAllUnordered(all);
}

/// A chapter that came out or, going by the ones before it, soon will.
class ChapterDay {
  const ChapterDay({
    required this.key,
    required this.name,
    required this.day,
    required this.expected,
    this.cover,
    this.number,
    this.catalogId,
  });

  final TitleKey key;
  final String name;
  final RemoteFile? cover;
  final DateTime day;
  final double? number;

  /// Whether the day is only what is likely.
  final bool expected;

  /// The title's number in the catalogue, when it is linked to one.
  final int? catalogId;
}

class ChapterDays {
  const ChapterDays({
    this.days = const [],
    this.irregular = 0,
    this.unlinked = 0,
    this.left = 0,
  });

  final List<ChapterDay> days;

  /// Manga that come at no regular time, or could not be asked about.
  final int irregular;

  /// Manga on the list that no extension was opened for yet.
  final int unlinked;

  /// How many are still to be looked at.
  final int left;
}

/// When the chapters of the manga that somebody reads come.
///
/// No catalogue knows this. It comes from the dates at the extensions, which
/// are asked at most twice a day for each title.
final chapterDaysProvider =
    AsyncNotifierProvider.autoDispose<ChapterCalendar, ChapterDays>(
      ChapterCalendar.new,
    );

class ChapterCalendar extends AsyncNotifier<ChapterDays> {
  /// Asking all of a long list would keep the sites busy for long.
  static const most = 60;
  static const _atOnce = 3;
  static const _fresh = Duration(hours: 12);

  @override
  Future<ChapterDays> build() async {
    final (:titles, :unlinked) = await _titles();
    final known = _read();
    final now = DateTime.now();
    final waiting = [
      for (final title in titles)
        if (known[_idOf(title.key)] case final rhythm
            when rhythm == null || now.difference(rhythm.at) > _fresh)
          title,
    ].take(most).toList();

    ChapterDays result() => ChapterDays(
      days: [
        for (final title in titles)
          if (known[_idOf(title.key)] case final rhythm?)
            ...rhythm.daysOf(title, now),
      ],
      irregular: titles
          .where((title) => known[_idOf(title.key)]?.next == null)
          .length,
      unlinked: unlinked,
      left: waiting.length,
    );

    if (waiting.isNotEmpty) {
      unawaited(
        Future(() async {
          Future<void> work() async {
            while (waiting.isNotEmpty && ref.mounted) {
              final title = waiting.first;
              waiting.remove(title);
              final rhythm = await _ask(title.key, now);
              if (rhythm != null) known[_idOf(title.key)] = rhythm;
              if (ref.mounted) state = AsyncData(result());
            }
          }

          await Future.wait([for (var i = 0; i < _atOnce; i++) work()]);
          final wanted = {for (final title in titles) _idOf(title.key)};
          known.removeWhere((id, _) => !wanted.contains(id));
          if (ref.mounted) {
            await ref
                .read(preferencesProvider.notifier)
                .set(
                  Settings.chapterRhythm,
                  jsonEncode(
                    known.map((id, value) => MapEntry(id, value.toJson())),
                  ),
                );
          }
        }),
      );
    }
    return result();
  }

  Future<_Rhythm?> _ask(TitleKey key, DateTime now) async {
    try {
      final source = await ref.read(sourceProvider(key.sourceId).future);
      final details = await source.details(key.entryId, key.type);
      return _Rhythm(
        at: now,
        next: expectedNext(details, now: now),
        number: numberAfter(details.units),
        out: {
          for (final unit in details.units)
            if (unit.publishedAt case final date?
                when now.difference(date) < const Duration(days: 60) &&
                    !date.isAfter(now))
              ?unit.number: date,
        },
      );
    } on Object catch (error) {
      debugPrint('No dates of ${key.entryId}: $error');
      return null;
    }
  }

  /// What is being read according to the list, and what is saved here.
  Future<({List<_Manga> titles, int unlinked})> _titles() async {
    final nameOf = ref.watch(titleOfProvider);
    // Whether it can be reached does not matter for what is saved here.
    final list = await ref
        .watch(myListProvider(MediaType.manga).future)
        .then(
          (list) => list ?? const <ListItem>[],
          onError: (_) => <ListItem>[],
        );
    final saved = await ref.watch(libraryProvider(MediaType.manga).future);
    final database = ref.read(databaseProvider);
    final links = await (database.select(
      database.links,
    )..where((t) => t.type.equalsValue(MediaType.manga))).get();
    links.sort((a, b) => b.chosenAt.compareTo(a.chosenAt));

    final titles = <String, _Manga>{};
    final covered = <int>{};
    var unlinked = 0;
    for (final ListItem(:media, :entry) in list) {
      if (entry.status != ListStatus.current &&
          entry.status != ListStatus.repeating) {
        continue;
      }
      final id = media.ids.anilist;
      covered.add(id);
      if (media.status == AiringStatus.finished) continue;
      final link = links
          .where((l) => l.anilistId == id && l.sourceId != localSourceId)
          .firstOrNull;
      if (link == null) {
        unlinked++;
        continue;
      }
      final key = (
        sourceId: link.sourceId,
        entryId: link.entryId,
        type: link.type,
      );
      titles[_idOf(key)] = _Manga(key, nameOf(media), media.cover, id);
    }
    for (final title in saved) {
      final link = links
          .where(
            (l) => l.sourceId == title.sourceId && l.entryId == title.entryId,
          )
          .firstOrNull;
      if (title.sourceId == localSourceId ||
          title.sourceId == catalogueId ||
          covered.contains(link?.anilistId)) {
        continue;
      }
      titles[_idOf(title.key)] = _Manga(
        title.key,
        title.name,
        title.cover,
        link?.anilistId,
      );
    }
    return (titles: titles.values.toList(), unlinked: unlinked);
  }

  Map<String, _Rhythm> _read() {
    final text = ref.read(preferencesProvider).get(Settings.chapterRhythm);
    if (text.isEmpty) return {};
    try {
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(text) as Map).entries)
          key as String: _Rhythm.fromJson((value as Map).cast()),
      };
    } on Object {
      return {}; // It is found out again.
    }
  }

  static String _idOf(TitleKey key) => '${key.sourceId}|${key.entryId}';
}

class _Manga {
  const _Manga(this.key, this.name, this.cover, this.catalogId);

  final TitleKey key;
  final String name;
  final RemoteFile? cover;
  final int? catalogId;
}

/// What a site said about one manga.
class _Rhythm {
  const _Rhythm({
    required this.at,
    required this.next,
    required this.number,
    required this.out,
  });

  factory _Rhythm.fromJson(Map<String, Object?> json) => _Rhythm(
    at: DateTime.parse(json['at']! as String),
    next: DateTime.tryParse('${json['next']}'),
    number: json['number'] as int?,
    out: {
      for (final MapEntry(:key, :value) in (json['out']! as Map).entries)
        double.parse(key as String): DateTime.parse(value as String),
    },
  );

  final DateTime at;
  final DateTime? next;
  final int? number;
  final Map<double, DateTime> out;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'next': next?.toIso8601String(),
    'number': number,
    'out': {
      for (final MapEntry(:key, :value) in out.entries)
        '$key': value.toIso8601String(),
    },
  };

  Iterable<ChapterDay> daysOf(_Manga manga, DateTime now) sync* {
    ChapterDay on(DateTime date, double? number, {bool expected = false}) =>
        ChapterDay(
          key: manga.key,
          name: manga.name,
          cover: manga.cover,
          catalogId: manga.catalogId,
          day: DateTime(date.year, date.month, date.day),
          number: number,
          expected: expected,
        );
    for (final MapEntry(key: number, value: date) in out.entries) {
      yield on(date, number);
    }
    if (next case final next?) {
      final today = dayFrom(now);
      final day = DateTime(next.year, next.month, next.day);
      // One that is late may come any day.
      yield on(
        day.isBefore(today) ? today : day,
        number?.toDouble(),
        expected: true,
      );
    }
  }
}
