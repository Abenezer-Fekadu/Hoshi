import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_api/tracker_api.dart';

import 'accounts.dart';
import 'progress_sync.dart';

final otherListsProvider = Provider<OtherLists>(OtherLists.new);

/// Something the person should hear about, shown by the shell. Each one is new,
/// so that the same words twice are shown twice.
final trackingNoticeProvider =
    NotifierProvider<TrackingNotice, ({String text})?>(TrackingNotice.new);

class TrackingNotice extends Notifier<({String text})?> {
  @override
  ({String text})? build() => null;

  @override
  bool updateShouldNotify(Object? previous, Object? next) => true;

  void say(String text) => state = (text: text);
}

/// When somebody uses more than one tracker, this carries what they change by
/// hand on the list they see over to the others. `ProgressSync` tells every
/// tracker by itself what was watched and read.
class OtherLists {
  OtherLists(this._ref);

  final Ref _ref;

  /// One after the other, so that "Undo" cannot overtake what it undoes.
  Future<void> _last = Future.value();

  /// Completes when everything so far was carried over.
  @visibleForTesting
  Future<void> get settled => _last;

  void changed(
    CatalogMedia media,
    ListChange change, {
    required ListEntry? before,
    required ListEntry after,
  }) {
    final wasPrivate = before?.isPrivate ?? false;
    final further = after.progress > (before?.progress ?? 0);
    _each(media, 'change', (tracker, id, token) async {
      if ((wasPrivate || after.isPrivate) && !tracker.hasPrivateEntries) return;
      final state = await tracker.state(token, media.type, id);
      final carried = carryOver(
        change,
        before: before,
        after: after,
        other: state.entry,
      );
      if (carried != null) await tracker.save(token, media.type, id, carried);
      // Progress can wait for a connection. The rest is not worth keeping.
    }, later: further ? after.progress : null);
  }

  void removed(ListItem item) {
    final ListItem(:media, :entry) = item;
    _each(media, 'removal', (tracker, id, token) async {
      if (entry.isPrivate && !tracker.hasPrivateEntries) return;
      final other = (await tracker.state(token, media.type, id)).entry;
      // One that is somewhere else has a story of its own.
      if (other != null && other.progress == entry.progress) {
        await tracker.remove(token, media.type, other.id);
      }
    });
  }

  void _each(
    CatalogMedia media,
    String what,
    Future<void> Function(Tracker tracker, int id, String token) action, {
    int? later,
  }) {
    final main = _ref.read(mainTrackerProvider).id;
    for (final tracker in _ref.read(connectedTrackersProvider)) {
      final id = tracker.idOf(media.ids);
      if (tracker.id == main || id == null) continue;
      _last = _last.then((_) async {
        try {
          await _ref
              .read(signInProvider(tracker.id).notifier)
              .withToken((signIn) => action(tracker, id, signIn.token));
        } on TrackerException catch (error) {
          if (error.temporary && later != null) {
            await _ref
                .read(progressSyncProvider)
                .note(tracker, media.type, id, later);
            return;
          }
          debugPrint('Not carried over to ${tracker.name}: $error');
          _ref
              .read(trackingNoticeProvider.notifier)
              .say('The $what did not reach ${tracker.name}. ${error.message}');
        }
      });
    }
  }
}
