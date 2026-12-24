import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType, MediaUnit;
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../sources/source_providers.dart';
import 'accounts.dart';
import 'links.dart';
import 'my_list.dart';

final progressSyncProvider = Provider<ProgressSync>(ProgressSync.new);

/// How many titles still have to be updated at a tracker.
final pendingCountProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(progressSyncProvider).watchPending(),
);

/// Tells the trackers what was watched and read. Everything is written down
/// first and sent after, so nothing is lost without a connection.
class ProgressSync {
  ProgressSync(this._ref);

  final Ref _ref;
  Future<void>? _sending;
  var _again = false;

  AppDatabase get _db => _ref.read(databaseProvider);

  Stream<int> watchPending() =>
      _db.select(_db.pendingUpdates).watch().map((rows) => rows.length);

  Future<void> finished(TitleKey key, MediaUnit unit) async {
    final number = unit.number;
    if (number == null || !_ref.read(preferencesProvider).updateLists) return;
    final link = await _ref.read(linkRepositoryProvider).watchLink(key).first;
    if (link == null) return;
    final ids = MediaIds(anilist: link.anilistId, mal: link.malId);
    for (final tracker in _ref.read(trackersProvider)) {
      final signIn = await _ref.read(signInProvider(tracker.id).future);
      final id = tracker.idOf(ids);
      // Chapter 10.5 comes after 10 but does not count as one more.
      if (signIn != null && id != null) {
        await _write(tracker.id, id, number.floor());
      }
    }
    await send();
  }

  Future<void> _write(String trackerId, int mediaId, int progress) =>
      _db.transaction(() async {
        final waiting = await _row(trackerId, mediaId).getSingleOrNull();
        await _db
            .into(_db.pendingUpdates)
            .insertOnConflictUpdate(
              PendingUpdatesCompanion.insert(
                trackerId: trackerId,
                mediaId: mediaId,
                progress: math.max(progress, waiting?.progress ?? 0),
              ),
            );
      });

  SimpleSelectStatement<$PendingUpdatesTable, PendingUpdate> _row(
    String trackerId,
    int mediaId,
  ) => _db.select(_db.pendingUpdates)
    ..where((t) => t.trackerId.equals(trackerId) & t.mediaId.equals(mediaId));

  /// Sends whatever is waiting. Called when the app opens or comes back, when
  /// somebody signs in, and after every finished episode or chapter.
  Future<void> send() {
    _again = true;
    return _sending ??= _sendAll().whenComplete(() => _sending = null);
  }

  Future<void> _sendAll() async {
    while (_again) {
      _again = false;
      for (final tracker in _ref.read(trackersProvider)) {
        final waiting = await (_db.select(
          _db.pendingUpdates,
        )..where((t) => t.trackerId.equals(tracker.id))).get();
        if (waiting.isEmpty ||
            await _ref.read(signInProvider(tracker.id).future) == null) {
          continue;
        }
        for (final update in waiting) {
          try {
            await _send(tracker, update);
          } on TrackerException catch (error) {
            debugPrint('Not sent to ${tracker.name}: $error');
            // The rest would fail in the same way.
            if (error.temporary || error.signedOut) break;
          }
          // Unless more was finished in the meantime.
          await (_db.delete(_db.pendingUpdates)..where(
                (t) =>
                    t.trackerId.equals(update.trackerId) &
                    t.mediaId.equals(update.mediaId) &
                    t.progress.equals(update.progress),
              ))
              .go();
        }
      }
    }
  }

  Future<void> _send(Tracker tracker, PendingUpdate update) async {
    final accounts = _ref.read(signInProvider(tracker.id).notifier);
    final entry = await accounts.withToken((signIn) async {
      // Ask first: the list may have moved on from another device.
      final state = await tracker.state(signIn.token, update.mediaId);
      final change = advance(state, update.progress);
      return change == null
          ? null
          : tracker.save(
              signIn.token,
              update.mediaId,
              status: change.status,
              progress: change.progress,
            );
    });
    if (entry == null || tracker.id != _ref.read(mainTrackerProvider).id) {
      return;
    }
    final link =
        await (_db.select(_db.links)
              ..where((t) => t.anilistId.equals(update.mediaId))
              ..limit(1))
            .getSingleOrNull();
    _ref
        .read(myListProvider(link?.type ?? MediaType.anime).notifier)
        .show(update.mediaId, entry);
  }

  Future<void> forget(String trackerId) => (_db.delete(
    _db.pendingUpdates,
  )..where((t) => t.trackerId.equals(trackerId))).go();
}
