import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'accounts.dart';
import 'device_list.dart';
import 'other_lists.dart';

/// The person's anime or manga list, last changed first. Without an account it is
/// the one of this device. Null only while that changes.
final myListProvider =
    AsyncNotifierProvider.family<MyListNotifier, List<ListItem>?, MediaType>(
      MyListNotifier.new,
    );

/// A title's place on the list, or null.
final listEntryProvider = Provider.autoDispose
    .family<ListEntry?, ({MediaType type, int id})>(
      (ref, key) => ref.watch(
        myListProvider(key.type).select(
          (list) => list.value
              ?.where((item) => item.media.ids.anilist == key.id)
              .firstOrNull
              ?.entry,
        ),
      ),
    );

/// The lists the person made at the service themselves, by name.
final customListsProvider = Provider.autoDispose
    .family<List<String>, MediaType>(
      (ref, type) => ref
          .watch(
            myListProvider(type).select((list) {
              final names = {
                for (final item in list.value ?? const <ListItem>[])
                  ...item.customLists,
              };
              return _Names(names.toList()..sort());
            }),
          )
          .names,
    );

/// Compared by what is in it, so that a change of one title changes nothing.
class _Names {
  _Names(this.names);

  final List<String> names;

  @override
  bool operator ==(Object other) =>
      other is _Names && listEquals(other.names, names);

  @override
  int get hashCode => Object.hashAll(names);
}

class MyListNotifier extends AsyncNotifier<List<ListItem>?> {
  MyListNotifier(this.type);

  final MediaType type;

  @override
  Future<List<ListItem>?> build() async {
    // Once it is known who is signed in, or this would begin with one list and
    // go on with another.
    for (final tracker in ref.watch(trackersProvider)) {
      await ref.watch(signInProvider(tracker.id).selectAsync((_) => null));
    }
    final tracker = ref.watch(mainTrackerProvider);
    final provider = signInProvider(tracker.id);
    // Not again when only the token is renewed.
    final account = await ref.watch(
      provider.selectAsync((signIn) => signIn?.account.id),
    );
    if (account == null) return null;
    return ref
        .read(provider.notifier)
        .withToken((s) => tracker.list(s.token, s.account, type));
  }

  Future<void> save(CatalogMedia media, ListChange change) async {
    final tracker = ref.read(mainTrackerProvider);
    final id = tracker.idOf(media.ids);
    if (id == null) {
      throw TrackerException('${tracker.name} does not have this title.');
    }
    final before = _entryOf(media.ids.anilist);
    final entry = await ref
        .read(signInProvider(tracker.id).notifier)
        .withToken(
          (s) => tracker is DeviceList
              ? tracker.save(s.token, type, id, change, media: media)
              : tracker.save(s.token, type, id, change),
        );
    show(media.ids.anilist, entry, media: media);
    ref
        .read(otherListsProvider)
        .changed(media, change, before: before, after: entry);
  }

  Future<void> remove(ListItem item) async {
    final tracker = ref.read(mainTrackerProvider);
    await ref
        .read(signInProvider(tracker.id).notifier)
        .withToken((s) => tracker.remove(s.token, type, item.entry.id));
    ref.read(otherListsProvider).removed(item);
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final other in list)
        if (other.entry.id != item.entry.id) other,
    ]);
  }

  ListEntry? _entryOf(int id) => state.value
      ?.where((item) => item.media.ids.anilist == id)
      .firstOrNull
      ?.entry;

  /// Shows that the tracker has taken a title off the list.
  void hide(int id) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final item in list)
        if (item.media.ids.anilist != id) item,
    ]);
  }

  /// Shows a change that the tracker has accepted.
  void show(int id, ListEntry entry, {CatalogMedia? media}) {
    final list = state.value;
    if (list == null) return;
    final before = list
        .where((item) => item.media.ids.anilist == id)
        .firstOrNull;
    final known = media ?? before?.media;
    if (known == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData([
      ListItem(known, entry, customLists: before?.customLists ?? const {}),
      for (final item in list)
        if (item.media.ids.anilist != id) item,
    ]);
  }
}
