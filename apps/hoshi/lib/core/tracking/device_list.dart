import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../providers.dart';
import 'catalogue_providers.dart';

/// The list of somebody without an account.
final deviceListProvider = Provider<DeviceList>(DeviceList.new);

extension TrackerListName on Tracker {
  /// Such as "your AniList list".
  String get listName => this is DeviceList ? 'your list' : 'your $name list';

  /// The same at the start of a sentence.
  String get listTitle => this is DeviceList ? 'Your list' : 'Your $name list';
}

/// Keeps a list on this device, in the way of any other [Tracker], so that
/// everything that works with an account works without one.
class DeviceList implements Tracker {
  DeviceList(this._ref);

  /// Not a name that a service has.
  static const trackerId = 'device';

  /// How long what the catalogue said about a title is good enough. New
  /// episodes come once a week.
  static const _fresh = Duration(hours: 6);

  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  @override
  String get id => trackerId;

  @override
  String get name => 'this device';

  @override
  int get scoreSteps => 20;

  /// Nobody else sees any of it.
  @override
  bool get hasPrivateEntries => false;

  @override
  Duration get pace => Duration.zero;

  @override
  bool get listHasGaps => false;

  @override
  int? idOf(MediaIds ids) => ids.anilist == 0 ? null : ids.anilist;

  // Nobody has to sign in.

  @override
  bool isClientId(String text) => false;

  @override
  Uri signInUrl(String clientId, String secret) => throw _noAccounts;

  @override
  Future<Credentials> signIn(String clientId, String answer, String secret) =>
      throw _noAccounts;

  @override
  Future<Credentials> renew(String clientId, Credentials old) =>
      throw _noAccounts;

  @override
  Future<Account> account(String token) async => const Account(id: 0, name: '');

  static const _noAccounts = TrackerException('This needs no account.');

  Expression<bool> _is($ListedTitlesTable t, MediaType type, int id) =>
      t.type.equalsValue(type) & t.anilistId.equals(id);

  Future<ListedTitle?> _row(MediaType type, int id) => (_db.select(
    _db.listedTitles,
  )..where((t) => _is(t, type, id))).getSingleOrNull();

  /// Whether there is anything on it.
  Future<bool> get isEmpty async =>
      (await (_db.select(_db.listedTitles)..limit(1)).get()).isEmpty;

  /// The last changed first. What the catalogue said before is enough while it
  /// cannot be asked.
  @override
  Future<List<ListItem>> list(
    String token,
    Account account,
    MediaType type,
  ) async {
    final rows =
        await (_db.select(_db.listedTitles)
              ..where((t) => t.type.equalsValue(type))
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
    final now = DateTime.now();
    final old = [
      for (final row in rows)
        if (row.media == null ||
            row.mediaAt == null ||
            now.difference(row.mediaAt!).abs() > _fresh)
          row.anilistId,
    ];
    var asked = const <int, CatalogMedia>{};
    TrackerException? failure;
    if (old.isNotEmpty) {
      try {
        asked = await _ask(type, old);
      } on TrackerException catch (error) {
        debugPrint('Titles of this device are as they were: $error');
        failure = error;
      }
    }
    final items = [
      for (final row in rows)
        if (asked[row.anilistId] ?? _mediaOf(row) case final media?)
          ListItem(media, _entryOf(row)),
    ];
    if (items.isEmpty && rows.isNotEmpty && failure != null) throw failure;
    return items;
  }

  /// What the catalogue says about these titles, which is kept.
  Future<Map<int, CatalogMedia>> _ask(MediaType type, List<int> ids) async {
    final found = await _ref.read(catalogueProvider).byIds(type, ids);
    await _db.transaction(() async {
      for (final media in found) {
        await (_db.update(_db.listedTitles)
              ..where((t) => _is(t, type, media.ids.anilist)))
            .write(_described(media));
      }
    });
    return {for (final media in found) media.ids.anilist: media};
  }

  static ListedTitlesCompanion _described(CatalogMedia media) =>
      ListedTitlesCompanion(
        media: Value(jsonEncode(mediaToJson(media))),
        mediaAt: Value(DateTime.now()),
      );

  static CatalogMedia? _mediaOf(ListedTitle row) {
    final text = row.media;
    if (text == null) return null;
    try {
      return mediaFromJson((jsonDecode(text) as Map).cast());
    } on Object catch (error) {
      debugPrint('A title of this device could not be read: $error');
      return null;
    }
  }

  static ListEntry _entryOf(ListedTitle row) => ListEntry(
    id: row.anilistId,
    status: row.status,
    progress: row.progress,
    volumes: row.volumes,
    score: row.score,
    repeats: row.repeats,
    startedOn: row.startedOn,
    finishedOn: row.finishedOn,
    notes: row.notes,
    updatedAt: row.updatedAt,
  );

  @override
  Future<TrackedState> state(String token, MediaType type, int mediaId) async {
    final row = await _row(type, mediaId);
    var media = row == null ? null : _mediaOf(row);
    if (media == null) {
      try {
        media = (await _ask(type, [mediaId]))[mediaId];
      } on TrackerException catch (error) {
        // Then nobody knows how many there are.
        debugPrint('Nothing is known about a title: $error');
      }
    }
    return (
      entry: row == null ? null : _entryOf(row),
      unitCount: media?.unitCount,
    );
  }

  /// [media] saves asking the catalogue about the title.
  @override
  Future<ListEntry> save(
    String token,
    MediaType type,
    int mediaId,
    ListChange change, {
    CatalogMedia? media,
  }) => _db.transaction(() async {
    final old = await _row(type, mediaId);
    final row = ListedTitle(
      type: type,
      anilistId: mediaId,
      status: change.status ?? old?.status ?? ListStatus.planning,
      progress: change.progress ?? old?.progress ?? 0,
      volumes: change.volumes ?? old?.volumes ?? 0,
      score: change.score ?? old?.score ?? 0,
      repeats: change.repeats ?? old?.repeats ?? 0,
      startedOn: change.startedOn == null
          ? old?.startedOn
          : change.startedOn!.date,
      finishedOn: change.finishedOn == null
          ? old?.finishedOn
          : change.finishedOn!.date,
      notes: change.notes ?? old?.notes ?? '',
      media: old?.media,
      mediaAt: old?.mediaAt,
      updatedAt: DateTime.now(),
    );
    await _db.into(_db.listedTitles).insertOnConflictUpdate(row);
    if (media != null) {
      await (_db.update(
        _db.listedTitles,
      )..where((t) => _is(t, type, mediaId))).write(_described(media));
    }
    return _entryOf(row);
  });

  @override
  Future<void> remove(String token, MediaType type, int entryId) =>
      (_db.delete(_db.listedTitles)..where((t) => _is(t, type, entryId))).go();
}

/// What is needed to show a title on a list without asking the catalogue.
Map<String, Object?> mediaToJson(CatalogMedia media) => {
  'anilist': media.ids.anilist,
  'mal': media.ids.mal,
  'type': media.type.name,
  'english': media.titles.english,
  'romaji': media.titles.romaji,
  'native': media.titles.native,
  'synonyms': media.titles.synonyms,
  'cover': media.cover?.url.toString(),
  'banner': media.banner?.url.toString(),
  'format': media.format,
  'country': media.country,
  'status': media.status?.name,
  'units': media.unitCount,
  'volumes': media.volumeCount,
  'minutes': media.minutesPerUnit,
  'score': media.score,
  'year': media.year,
  'genres': media.genres,
  'next': media.next?.number,
  'nextAt': media.next?.airsAt.toIso8601String(),
};

CatalogMedia mediaFromJson(Map<String, Object?> json) {
  RemoteFile? file(Object? url) =>
      url is String ? RemoteFile(Uri.parse(url)) : null;
  final next = json['next'] as int?;
  return CatalogMedia(
    ids: MediaIds(anilist: json['anilist']! as int, mal: json['mal'] as int?),
    type: MediaType.values.byName(json['type']! as String),
    titles: MediaTitles(
      english: json['english'] as String?,
      romaji: json['romaji'] as String?,
      native: json['native'] as String?,
      synonyms: (json['synonyms']! as List).cast(),
    ),
    cover: file(json['cover']),
    banner: file(json['banner']),
    format: json['format'] as String?,
    country: json['country'] as String?,
    status: AiringStatus.values.asNameMap()[json['status']],
    unitCount: json['units'] as int?,
    volumeCount: json['volumes'] as int?,
    minutesPerUnit: json['minutes'] as int?,
    score: json['score'] as int?,
    year: json['year'] as int?,
    genres: (json['genres']! as List).cast(),
    next: next == null
        ? null
        : NextEpisode(next, DateTime.parse(json['nextAt']! as String)),
  );
}
