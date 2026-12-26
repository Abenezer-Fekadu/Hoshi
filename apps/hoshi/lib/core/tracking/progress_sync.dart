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

/// Something was finished, and nobody has said yet whether that should go to
/// their lists.
typedef UpdateQuestion = ({TitleLink link, int progress});

/// Shown by the app's frame once the reader or player is closed.
final updateQuestionProvider =
    NotifierProvider<UpdateQuestionNotifier, UpdateQuestion?>(
      UpdateQuestionNotifier.new,
    );

class UpdateQuestionNotifier extends Notifier<UpdateQuestion?> {
  @override
  UpdateQuestion? build() => null;

  /// Several chapters in a row make one question.
  void ask(UpdateQuestion question) => state =
      state?.link.anilistId == question.link.anilistId &&
          state!.progress > question.progress
      ? state
      : question;

  UpdateQuestion? take() {
    final question = state;
    state = null;
    return question;
  }
}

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
    if (number == null ||
        !_ref.read(preferencesProvider).get(Settings.updateLists)) {
      return;
    }
    final link = await _ref.read(linkRepositoryProvider).watchLink(key).first;
    if (link == null) return;
    final preferences = _ref.read(preferencesProvider);
    // Chapter 10.5 comes after 10 but does not count as one more.
    final progress = number.floor();
    if (progress < 1 && !preferences.get(Settings.trackZero)) return;
    if (preferences.get(Settings.askToUpdate)) {
      switch (preferences.get(Settings.updatesOf(link.anilistId))) {
        case 'yes':
          break;
        case 'no':
          return;
        default:
          _ref.read(updateQuestionProvider.notifier).ask((
            link: link,
            progress: progress,
          ));
          return;
      }
    }
    await _noteEverywhere(link, progress);
  }

  /// What the person said about [question]. It holds for the title from now
  /// on.
  Future<void> answer(UpdateQuestion question, {required bool update}) async {
    await _ref
        .read(preferencesProvider.notifier)
        .set(
          Settings.updatesOf(question.link.anilistId),
          update ? 'yes' : 'no',
        );
    if (update) await _noteEverywhere(question.link, question.progress);
  }

  Future<void> _noteEverywhere(TitleLink link, int progress) async {
    for (final tracker in _ref.read(trackersProvider)) {
      final signIn = await _ref.read(signInProvider(tracker.id).future);
      final id = tracker.idOf(link.ids);
      if (signIn != null && id != null) {
        await note(tracker, link.type, id, progress);
      }
    }
    await send();
  }

  /// Writes down that somebody got to [progress], to be sent by [send].
  Future<void> note(
    Tracker tracker,
    MediaType type,
    int mediaId,
    int progress,
  ) => _db.transaction(() async {
    final waiting = await (_db.select(
      _db.pendingUpdates,
    )..where((t) => _is(t, tracker.id, type, mediaId))).getSingleOrNull();
    await _db
        .into(_db.pendingUpdates)
        .insertOnConflictUpdate(
          PendingUpdatesCompanion.insert(
            trackerId: tracker.id,
            type: type,
            mediaId: mediaId,
            progress: math.max(progress, waiting?.progress ?? 0),
          ),
        );
  });

  Expression<bool> _is(
    $PendingUpdatesTable t,
    String trackerId,
    MediaType type,
    int mediaId,
  ) =>
      t.trackerId.equals(trackerId) &
      t.type.equalsValue(type) &
      t.mediaId.equals(mediaId);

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
                    _is(t, update.trackerId, update.type, update.mediaId) &
                    t.progress.equals(update.progress),
              ))
              .go();
        }
      }
    }
  }

  Future<void> _send(Tracker tracker, PendingUpdate update) async {
    final link = await _linkOf(tracker, update);
    if (await _isPrivate(tracker, link)) return;
    final accounts = _ref.read(signInProvider(tracker.id).notifier);
    final entry = await accounts.withToken((signIn) async {
      // Ask first: the list may have moved on from another device.
      final state = await tracker.state(
        signIn.token,
        update.type,
        update.mediaId,
      );
      final change = advance(state, update.progress, today: DateTime.now());
      return change == null
          ? null
          : tracker.save(signIn.token, update.type, update.mediaId, change);
    });
    if (entry == null || tracker.id != _ref.read(mainTrackerProvider).id) {
      return;
    }
    if (link == null) return;
    _ref.read(myListProvider(update.type).notifier).show(link.anilistId, entry);
  }

  Future<TitleLink?> _linkOf(Tracker tracker, PendingUpdate update) async {
    final links = await (_db.select(
      _db.links,
    )..where((t) => t.type.equalsValue(update.type))).get();
    return links
        .where((link) => tracker.idOf(link.ids) == update.mediaId)
        .firstOrNull;
  }

  /// Whether the person hides the title at another service while [tracker]
  /// would show it to everybody.
  Future<bool> _isPrivate(Tracker tracker, TitleLink? link) async {
    if (tracker.hasPrivateEntries || link == null) return false;
    for (final other in _ref.read(connectedTrackersProvider)) {
      final id = other.idOf(link.ids);
      if (!other.hasPrivateEntries || id == null) continue;
      final state = await _ref
          .read(signInProvider(other.id).notifier)
          .withToken((s) => other.state(s.token, link.type, id));
      if (state.entry?.isPrivate ?? false) return true;
    }
    return false;
  }

  Future<void> forget(String trackerId) => (_db.delete(
    _db.pendingUpdates,
  )..where((t) => t.trackerId.equals(trackerId))).go();
}
