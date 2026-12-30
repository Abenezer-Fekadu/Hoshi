import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart' show MediaType, MediaUnit;

import '../database/database.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../tracking/links.dart';
import 'source_providers.dart';

/// For trying the app against the practice site instead of the real services.
const _practice = String.fromEnvironment('MAL_URL');

enum PartKind { opening, ending, recap }

/// A part of an episode that can be skipped.
@immutable
class EpisodePart {
  const EpisodePart(this.kind, this.start, this.end, {this.outOf});

  final PartKind kind;
  final Duration start;
  final Duration end;

  /// How long the video was in which somebody measured this. Another version
  /// can begin a little later.
  final Duration? outOf;

  bool fits(Duration duration) =>
      outOf == null || (outOf! - duration).inSeconds.abs() <= 20;
}

/// Which episodes of an anime are not part of its story, by number.
@immutable
class EpisodeKinds {
  const EpisodeKinds({this.filler = const {}, this.recaps = const {}});

  static const none = EpisodeKinds();

  final Set<int> filler;
  final Set<int> recaps;

  String? labelOf(MediaUnit unit) => _has(filler, unit)
      ? 'Filler'
      : _has(recaps, unit)
      ? 'Recap'
      : null;

  static bool _has(Set<int> numbers, MediaUnit unit) =>
      unit.number != null && numbers.contains(unit.number);

  /// [units] without what the person does not want to see. [kept] stays.
  List<MediaUnit> pick(
    List<MediaUnit> units,
    AppPreferences preferences, {
    String? kept,
  }) {
    final without = {
      if (preferences.get(Settings.skipFiller)) ...filler,
      if (preferences.get(Settings.skipRecaps)) ...recaps,
    };
    if (without.isEmpty) return units;
    return [
      for (final unit in units)
        if (unit.id == kept || !_has(without, unit)) unit,
    ];
  }
}

/// Asks services made by volunteers. They know a title by its number at
/// MyAnimeList or AniList, and are told nothing else.
class EpisodeFactsService {
  EpisodeFactsService(
    this._client,
    this._db, {
    Uri? parts,
    Uri? kinds,
    Uri? notes,
    DateTime Function()? now,
  }) : _parts = parts ?? Uri.parse('https://api.aniskip.com/v2'),
       _kinds = kinds ?? jikanAddress,
       _notes = notes ?? Uri.parse('https://api.ani.zip/mappings'),
       _now = now ?? DateTime.now;

  static const _patience = Duration(seconds: 5);

  final http.Client _client;
  final AppDatabase _db;
  final Uri _parts;
  final Uri _kinds;
  final Uri _notes;
  final DateTime Function() _now;

  /// Empty when nobody measured this episode yet.
  Future<List<EpisodePart>> parts(int malId, int episode) async {
    final answer = await _get(
      _parts.replace(
        path: '${_parts.path}/skip-times/$malId/$episode',
        query:
            'types[]=op&types[]=ed&types[]=mixed-op&types[]=mixed-ed'
            '&types[]=recap&episodeLength=0',
      ),
    );
    return answer == null ? const [] : readParts(answer);
  }

  @visibleForTesting
  static List<EpisodePart> readParts(Object? answer) {
    if (answer is! Map || answer['results'] is! List) return const [];
    Duration time(num seconds) =>
        Duration(milliseconds: (seconds * 1000).round());
    return [
      for (final part in answer['results'] as List)
        if (part
            case {
              'interval': {
                'startTime': final num start,
                'endTime': final num end,
              },
              'skipType': final String type,
            }
            when end > start)
          EpisodePart(
            switch (type) {
              'op' || 'mixed-op' => PartKind.opening,
              'ed' || 'mixed-ed' => PartKind.ending,
              _ => PartKind.recap,
            },
            time(start),
            time(end),
            outOf: switch (part['episodeLength']) {
              final num length when length > 0 => time(length),
              _ => null,
            },
          ),
    ];
  }

  /// Remembered for a week: a long series takes many requests.
  Future<EpisodeKinds> kinds(int malId) async {
    // Next to the player's own values, which are no settings.
    final key = '${playerKeyPrefix}kinds:$malId';
    final row = await (_db.select(
      _db.preferences,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    final saved = row == null ? null : jsonDecode(row.value) as Map;
    final at = DateTime.tryParse('${saved?['at']}');
    if (saved != null &&
        at != null &&
        _now().difference(at) < const Duration(days: 7)) {
      return _read(saved);
    }
    final filler = <int>[], recaps = <int>[];
    // A hundred on each page. No anime has as many as this allows.
    for (var page = 1; page <= 30; page++) {
      final answer = await _get(
        _kinds.replace(
          path: '${_kinds.path}/anime/$malId/episodes',
          queryParameters: {'page': '$page'},
        ),
      );
      if (answer is! Map || answer['data'] is! List) {
        // What was known before is better than half of something new.
        return saved == null ? EpisodeKinds.none : _read(saved);
      }
      for (final episode in answer['data'] as List) {
        if (episode case {'mal_id': final int number}) {
          if (episode['filler'] == true) filler.add(number);
          if (episode['recap'] == true) recaps.add(number);
        }
      }
      if (answer['pagination'] case {'has_next_page': true}) {
        // It allows three requests a second.
        await Future<void>.delayed(const Duration(milliseconds: 400));
      } else {
        break;
      }
    }
    final found = {
      'at': _now().toIso8601String(),
      'filler': filler,
      'recaps': recaps,
    };
    await _db
        .into(_db.preferences)
        .insertOnConflictUpdate(
          PreferencesCompanion(
            key: Value(key),
            value: Value(jsonEncode(found)),
          ),
        );
    return _read(found);
  }

  static EpisodeKinds _read(Map<Object?, Object?> saved) => EpisodeKinds(
    filler: {...(saved['filler'] as List? ?? const []).cast<int>()},
    recaps: {...(saved['recaps'] as List? ?? const []).cast<int>()},
  );

  /// What ani.zip knows about the episodes of an anime, by its number at
  /// AniList. See `EpisodeNotes.readNotes`.
  Future<Object?> notes(int anilistId) =>
      _get(_notes.replace(queryParameters: {'anilist_id': '$anilistId'}));

  /// Null when there is no answer: an episode plays just as well without.
  Future<Object?> _get(Uri url) => getJson(_client, url);
}

/// What a service answers, or null when it does not.
Future<Object?> getJson(http.Client client, Uri url) async {
  try {
    final response = await client
        .get(url)
        .timeout(EpisodeFactsService._patience);
    return response.statusCode == 200
        ? jsonDecode(utf8.decode(response.bodyBytes))
        : null;
  } on Exception catch (error) {
    debugPrint('No answer from ${url.host}: $error');
    return null;
  }
}

/// Jikan, which reads MyAnimeList.
final Uri jikanAddress = Uri.parse(
  _practice.isEmpty ? 'https://api.jikan.moe/v4' : '$_practice/jikan',
);

final episodeFactsProvider = Provider<EpisodeFactsService>(
  (ref) => EpisodeFactsService(
    ref.watch(httpClientProvider),
    ref.watch(databaseProvider),
    parts: _practice.isEmpty ? null : Uri.parse('$_practice/aniskip'),
    notes: _practice.isEmpty ? null : Uri.parse('$_practice/anizip'),
  ),
);

/// Which episodes of a title are filler, as far as anybody knows.
final episodeKindsProvider = FutureProvider.autoDispose
    .family<EpisodeKinds, TitleKey>((ref, key) async {
      if (key.type != MediaType.anime ||
          !ref.watch(
            preferencesProvider.select((p) => p.get(Settings.episodeFacts)),
          )) {
        return EpisodeKinds.none;
      }
      final link = await ref.watch(linkProvider(key).future);
      final mal = link?.ids.mal;
      if (mal == null) return EpisodeKinds.none;
      return ref.watch(episodeFactsProvider).kinds(mal);
    });

extension PickUnits on WidgetRef {
  /// [units] without the ones the person passes over.
  List<MediaUnit> pickUnits(TitleKey key, List<MediaUnit> units) =>
      (watch(episodeKindsProvider(key)).value ?? EpisodeKinds.none).pick(
        units,
        watch(preferencesProvider),
      );
}
