import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../local/local_source.dart' show localSourceId;
import '../net/offline.dart';
import '../preferences/preferences.dart' show playerKeyPrefix;
import '../providers.dart';
import '../sources/source_providers.dart';
import 'catalogue_providers.dart';
import 'links.dart';
import 'title_match.dart';

/// The pictures that the catalogue has of a title.
@immutable
class TitlePictures {
  const TitlePictures({this.cover, this.banner});

  factory TitlePictures.of(CatalogMedia media) =>
      TitlePictures(cover: media.cover, banner: media.banner);

  static const none = TitlePictures();

  final RemoteFile? cover;

  /// A wide one.
  final RemoteFile? banner;
}

/// Which title pictures are wanted of. [catalogId] is its number in the
/// catalogue as far as the one who asks knows it.
typedef PicturedTitle = ({TitleKey key, String name, int? catalogId});

/// Finds pictures for titles whose site gives none, or none that can be shown:
/// some hand out addresses that only work for a few hours.
class PictureFinder {
  PictureFinder(this._catalogue, this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _fresh = Duration(days: 30);

  /// Somebody may add what is not there yet.
  static const _freshNothing = Duration(days: 3);

  /// Next to the player's own values, which are no settings.
  static const keyPrefix = '${playerKeyPrefix}pictures:';

  final Catalogue _catalogue;
  final AppDatabase _db;
  final DateTime Function() _now;

  final _waiting = <MediaType, Map<int, Completer<TitlePictures>>>{};
  Future<void> _searching = Future.value();

  /// Those of the title with this number. A list full of them asks once.
  Future<TitlePictures> byId(MediaType type, int id) =>
      _remembered('${type.name}:$id', () {
        final batch = _waiting.putIfAbsent(type, () {
          Timer(const Duration(milliseconds: 40), () => _ask(type));
          return {};
        });
        return batch.putIfAbsent(id, Completer.new).future;
      });

  Future<void> _ask(MediaType type) async {
    final batch = _waiting.remove(type)!;
    try {
      final found = {
        for (final media in await _catalogue.byIds(type, [...batch.keys]))
          media.ids.anilist: TitlePictures.of(media),
      };
      for (final MapEntry(key: id, value: answer) in batch.entries) {
        answer.complete(found[id] ?? TitlePictures.none);
      }
    } on Object catch (error) {
      for (final answer in batch.values) {
        answer.completeError(error);
      }
    }
  }

  /// Those of a title that nobody has linked to the catalogue. None unless
  /// its name leaves no doubt.
  Future<TitlePictures> byName(MediaType type, String name) =>
      _remembered('${type.name}:$name', () {
        // One after the other: AniList allows few requests.
        final search = _searching.then((_) async {
          final page = await _catalogue.search(name, type, 1);
          for (final media in page.media) {
            if (media.titles.all.any((title) => similarity(title, name) == 1)) {
              return TitlePictures.of(media);
            }
          }
          return TitlePictures.none;
        });
        _searching = search.then<void>((_) {}, onError: (_) {});
        return search;
      });

  Future<TitlePictures> _remembered(
    String name,
    Future<TitlePictures> Function() ask,
  ) async {
    final key = '$keyPrefix$name';
    final row = await (_db.select(
      _db.preferences,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    final saved = row == null ? null : jsonDecode(row.value) as Map;
    RemoteFile? file(Object? url) =>
        url is String ? RemoteFile(Uri.parse(url)) : null;
    final before = TitlePictures(
      cover: file(saved?['cover']),
      banner: file(saved?['banner']),
    );
    final age = saved == null
        ? null
        : _now().difference(DateTime.parse(saved['at'] as String));
    if (age != null && age < (before.cover == null ? _freshNothing : _fresh)) {
      return before;
    }
    try {
      final found = await ask();
      await _db
          .into(_db.preferences)
          .insertOnConflictUpdate(
            PreferencesCompanion.insert(
              key: key,
              value: jsonEncode({
                'at': _now().toIso8601String(),
                'cover': ?found.cover?.url.toString(),
                'banner': ?found.banner?.url.toString(),
              }),
            ),
          );
      return found;
    } on TrackerException catch (error) {
      debugPrint('No pictures of $name: ${error.message}');
      return before;
    }
  }
}

final pictureFinderProvider = Provider<PictureFinder>(
  (ref) =>
      PictureFinder(ref.watch(catalogueProvider), ref.watch(databaseProvider)),
);

/// Never fails: a title is worth showing without a picture.
final titlePicturesProvider = FutureProvider.autoDispose
    .family<TitlePictures, PicturedTitle>((ref, title) async {
      final (:key, :name, :catalogId) = title;
      final finder = ref.watch(pictureFinderProvider);
      ref.watch(offlineProvider.select((offline) => offline.isOn));
      try {
        final number = key.sourceId == catalogueId
            ? int.tryParse(key.entryId)
            : catalogId ??
                  (await ref.watch(linkProvider(key).future))?.anilistId;
        if (number != null) return await finder.byId(key.type, number);
        // What somebody keeps on this device is nobody's business.
        if (key.sourceId == localSourceId) return TitlePictures.none;
        return await finder.byName(key.type, name);
      } on Object catch (error) {
        debugPrint('No pictures: $error');
        return TitlePictures.none;
      }
    });
