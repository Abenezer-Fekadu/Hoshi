import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'accounts.dart';

/// The person's anime or manga list, last changed first. Null while nobody is
/// signed in.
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

class MyListNotifier extends AsyncNotifier<List<ListItem>?> {
  MyListNotifier(this.type);

  final MediaType type;

  @override
  Future<List<ListItem>?> build() async {
    final tracker = ref.watch(mainTrackerProvider);
    final provider = signInProvider(tracker.id);
    if (await ref.watch(provider.future) == null) return null;
    return ref
        .read(provider.notifier)
        .withToken((s) => tracker.list(s.token, s.account, type));
  }

  Future<void> save(
    CatalogMedia media, {
    ListStatus? status,
    int? progress,
    int? score,
  }) async {
    final tracker = ref.read(mainTrackerProvider);
    final entry = await ref
        .read(signInProvider(tracker.id).notifier)
        .withToken(
          (s) => tracker.save(
            s.token,
            media.ids.anilist,
            status: status,
            progress: progress,
            score: score,
          ),
        );
    show(media.ids.anilist, entry, media: media);
  }

  Future<void> remove(ListItem item) async {
    final tracker = ref.read(mainTrackerProvider);
    await ref
        .read(signInProvider(tracker.id).notifier)
        .withToken((s) => tracker.remove(s.token, item.entry.id));
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final other in list)
        if (other.entry.id != item.entry.id) other,
    ]);
  }

  /// Shows a change that the tracker has accepted.
  void show(int id, ListEntry entry, {CatalogMedia? media}) {
    final list = state.value;
    if (list == null) return;
    final known =
        media ??
        list.where((item) => item.media.ids.anilist == id).firstOrNull?.media;
    if (known == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData([
      ListItem(known, entry),
      for (final item in list)
        if (item.media.ids.anilist != id) item,
    ]);
  }
}
