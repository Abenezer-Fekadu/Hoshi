import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../net/offline.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import 'accounts.dart';
import 'catalogue_providers.dart';

typedef FavouriteKey = ({FavouriteKind kind, int id});

FavouriteKey favouriteMedia(MediaType type, int id) => (
  kind: type == MediaType.anime ? FavouriteKind.anime : FavouriteKind.manga,
  id: id,
);

FavouriteKey favouritePerson(PersonKind kind, int id) => (
  kind: kind == PersonKind.staff
      ? FavouriteKind.staff
      : FavouriteKind.character,
  id: id,
);

/// Everything the person likes best, what was added last first.
final favouritesProvider = StreamProvider<List<SavedFavourite>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.favourites)
        ..where((t) => t.state.equalsValue(FavouriteState.removing).not())
        ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
      .watch();
});

final _favouriteKeysProvider = Provider<Set<FavouriteKey>>(
  (ref) => {
    for (final one
        in ref.watch(favouritesProvider).value ?? const <SavedFavourite>[])
      one.key,
  },
);

final isFavouriteProvider = Provider.autoDispose.family<bool, FavouriteKey>(
  (ref, key) => ref.watch(
    _favouriteKeysProvider.select((favourites) => favourites.contains(key)),
  ),
);

/// The service that keeps favourites, if somebody is signed in there.
final favouriteKeeperProvider =
    Provider<({Tracker tracker, FavouriteKeeper keeper})?>((ref) {
      for (final tracker in ref.watch(connectedTrackersProvider)) {
        if (tracker case final FavouriteKeeper keeper) {
          return (tracker: tracker, keeper: keeper);
        }
      }
      return null;
    });

/// Where favourites are kept besides this device, by name.
final sharedWithProvider = Provider<String?>(
  (ref) =>
      ref.watch(
        preferencesProvider.select((p) => p.get(Settings.shareFavourites)),
      )
      ? ref.watch(favouriteKeeperProvider)?.tracker.name
      : null,
);

final favouriteSyncProvider = Provider<FavouriteSync>(FavouriteSync.new);

extension SavedFavouriteX on SavedFavourite {
  FavouriteKey get key => (kind: kind, id: id);

  RemoteFile? get cover => switch (Uri.tryParse(coverUrl ?? '')) {
    final url? when url.hasScheme => RemoteFile(url),
    _ => null,
  };

  bool get isPerson =>
      kind == FavouriteKind.character || kind == FavouriteKind.staff;
}

/// Keeps favourites on this device, and in step with the service that knows
/// them. A change is written down first and sent after.
class FavouriteSync {
  FavouriteSync(this._ref);

  final Ref _ref;
  Future<void>? _sending;
  var _again = false;
  DateTime? _pulledAt;
  String? _pulledFor;

  AppDatabase get _db => _ref.read(databaseProvider);

  /// Null while they stay on this device.
  ({Tracker tracker, FavouriteKeeper keeper})? get _shared =>
      _ref.read(preferencesProvider).get(Settings.shareFavourites)
      ? _ref.read(favouriteKeeperProvider)
      : null;

  String? get sharedWith => _shared?.tracker.name;

  Expression<bool> _is($FavouritesTable t, FavouriteKey key) =>
      t.kind.equalsValue(key.kind) & t.id.equals(key.id);

  Future<void> set(
    FavouriteKey key, {
    required bool isFavourite,
    required String name,
    RemoteFile? cover,
  }) async {
    final shared = _shared != null;
    await _db.transaction(() async {
      final before = await (_db.select(
        _db.favourites,
      )..where((t) => _is(t, key))).getSingleOrNull();
      if (isFavourite) {
        await _db
            .into(_db.favourites)
            .insertOnConflictUpdate(
              SavedFavourite(
                kind: key.kind,
                id: key.id,
                name: name,
                coverUrl: cover == null ? null : '${cover.url}',
                addedAt: before?.addedAt ?? DateTime.now(),
                state: shared ? FavouriteState.adding : FavouriteState.here,
              ),
            );
      } else if (shared && before?.state != FavouriteState.here) {
        await (_db.update(_db.favourites)..where((t) => _is(t, key))).write(
          const FavouritesCompanion(state: Value(FavouriteState.removing)),
        );
      } else {
        await (_db.delete(_db.favourites)..where((t) => _is(t, key))).go();
      }
    });
    if (shared) send().ignore();
  }

  /// Adds the ones from this device to the service as well.
  Future<void> shareAll() async {
    if (_shared == null) return;
    await (_db.update(_db.favourites)
          ..where((t) => t.state.equalsValue(FavouriteState.here)))
        .write(const FavouritesCompanion(state: Value(FavouriteState.adding)));
    await send();
  }

  /// Sends what is waiting.
  Future<void> send() {
    _again = true;
    return _sending ??= _send().whenComplete(() => _sending = null);
  }

  Future<void> _send() async {
    while (_again) {
      _again = false;
      final shared = _shared;
      if (shared == null || _ref.read(offlineProvider).isOn) return;
      final waiting =
          await (_db.select(_db.favourites)
                ..where(
                  (t) => t.state.isInValues([
                    FavouriteState.adding,
                    FavouriteState.removing,
                  ]),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.addedAt)]))
              .get();
      for (final one in waiting) {
        final adding = one.state == FavouriteState.adding;
        // Unless the person changed their mind in the meantime.
        Expression<bool> same($FavouritesTable t) =>
            _is(t, one.key) & t.state.equalsValue(one.state);
        var next = adding ? FavouriteState.there : null;
        try {
          await _ref
              .read(signInProvider(shared.tracker.id).notifier)
              .withToken(
                (signIn) => shared.keeper.setFavourite(
                  signIn.token,
                  one.kind,
                  one.id,
                  isFavourite: adding,
                ),
              );
        } on TrackerException catch (error) {
          debugPrint('A favourite was not sent: $error');
          // The rest would fail in the same way. Later, then.
          if (error.temporary || error.signedOut) return;
          next = adding ? FavouriteState.here : FavouriteState.there;
        }
        if (next == null) {
          await (_db.delete(_db.favourites)..where(same)).go();
        } else {
          await (_db.update(
            _db.favourites,
          )..where(same)).write(FavouritesCompanion(state: Value(next)));
        }
      }
    }
  }

  /// Asks the service, unless that was done a moment ago.
  Future<void> pull({bool force = false}) async {
    final shared = _shared;
    if (shared == null || _ref.read(offlineProvider).isOn) return;
    final last = _pulledAt;
    final now = DateTime.now();
    if (!force &&
        last != null &&
        _pulledFor == shared.tracker.id &&
        now.difference(last) < const Duration(minutes: 30)) {
      return;
    }
    await send();
    final found = await _ref
        .read(signInProvider(shared.tracker.id).notifier)
        .withToken((signIn) => shared.keeper.favourites(signIn.token));
    _pulledAt = now;
    _pulledFor = shared.tracker.id;
    final nameOf = _ref.read(titleOfProvider);
    await _db.transaction(() async {
      final known = {
        for (final one in await _db.select(_db.favourites).get()) one.key: one,
      };
      for (final (index, one) in found.indexed) {
        final key = (kind: one.kind, id: one.id);
        final before = known.remove(key);
        if (before != null &&
            (before.state == FavouriteState.adding ||
                before.state == FavouriteState.removing)) {
          continue;
        }
        await _db
            .into(_db.favourites)
            .insertOnConflictUpdate(
              SavedFavourite(
                kind: one.kind,
                id: one.id,
                name: one.media == null ? one.name : nameOf(one.media!),
                coverUrl: one.picture == null ? null : '${one.picture!.url}',
                // Nobody says when it was. This keeps their order.
                addedAt:
                    before?.addedAt ?? now.subtract(Duration(seconds: index)),
                state: FavouriteState.there,
              ),
            );
      }
      // Taken away somewhere else.
      for (final one in known.values) {
        if (one.state != FavouriteState.there) continue;
        await (_db.delete(_db.favourites)..where((t) => _is(t, one.key))).go();
      }
    });
  }

  /// When somebody signs out: theirs go, those of this device stay.
  Future<void> forget(String trackerId) async {
    if (_ref
        .read(trackersProvider)
        .any(
          (tracker) => tracker.id == trackerId && tracker is! FavouriteKeeper,
        )) {
      return;
    }
    _pulledAt = null;
    await (_db.delete(_db.favourites)..where(
          (t) => t.state.isInValues([
            FavouriteState.there,
            FavouriteState.removing,
          ]),
        ))
        .go();
    await (_db.update(_db.favourites)
          ..where((t) => t.state.equalsValue(FavouriteState.adding)))
        .write(const FavouritesCompanion(state: Value(FavouriteState.here)));
  }
}
