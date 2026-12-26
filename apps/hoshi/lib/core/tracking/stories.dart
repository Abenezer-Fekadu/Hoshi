import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_api/tracker_api.dart';

import '../net/offline.dart';
import '../preferences/preferences.dart';
import 'accounts.dart';

/// What one person did lately, oldest first.
@immutable
class Reel {
  const Reel(this.by, this.stories);

  final Account by;
  final List<Story> stories;

  int get newest => stories.last.id;

  /// Where to begin: after what was [seen], or anew when that was all.
  int startAfter(int seen) {
    final index = stories.indexWhere((story) => story.id > seen);
    return index < 0 ? 0 : index;
  }
}

/// How long something stays a story.
const storyLife = Duration(hours: 48);

/// [stories] by person: first those with something new, then the others, and
/// of each the one who did something last at the front.
List<Reel> reelsOf(
  Iterable<Story> stories,
  Map<int, int> seen, {
  required int? me,
}) {
  final byPerson = <int, List<Story>>{};
  for (final story in stories) {
    if (story.by.id != me) (byPerson[story.by.id] ??= []).add(story);
  }
  return [
    for (final list in byPerson.values)
      Reel(list.first.by, list..sort((a, b) => a.id.compareTo(b.id))),
  ]..sort((a, b) {
    int rank(Reel reel) => reel.newest > (seen[reel.by.id] ?? 0) ? 0 : 1;
    final order = rank(a).compareTo(rank(b));
    return order != 0 ? order : b.newest.compareTo(a.newest);
  });
}

/// The last story seen of each person.
Map<int, int> readSeen(String text) {
  try {
    return {
      for (final MapEntry(:key, :value) in (jsonDecode(text) as Map).entries)
        int.parse('$key'): value as int,
    };
  } on Object {
    return {};
  }
}

/// The service whose members can be followed, if somebody is signed in there.
final communityProvider = Provider<({Tracker tracker, Community community})?>((
  ref,
) {
  for (final tracker in ref.watch(connectedTrackersProvider)) {
    if (tracker case final Community community) {
      return (tracker: tracker, community: community);
    }
  }
  return null;
});

/// Null where there are none: nobody is signed in, or only at a service
/// without them.
final storiesProvider = FutureProvider<List<Story>?>((ref) async {
  final found = ref.watch(communityProvider);
  if (found == null || ref.watch(offlineProvider).isOn) return null;
  return ref
      .read(signInProvider(found.tracker.id).notifier)
      .withToken(
        (signIn) => found.community.stories(
          signIn.token,
          since: DateTime.now().subtract(storyLife),
        ),
      );
});

final reelsProvider = Provider<List<Reel>>((ref) {
  final found = ref.watch(communityProvider);
  if (found == null) return const [];
  return reelsOf(
    ref.watch(storiesProvider).value ?? const [],
    readSeen(
      ref.watch(preferencesProvider.select((p) => p.get(Settings.seenStories))),
    ),
    me: ref.watch(
      signInProvider(found.tracker.id).select((s) => s.value?.account.id),
    ),
  );
});

/// Remembers that [story] was seen, and forgets people without any.
Future<void> markSeen(WidgetRef ref, Story story) async {
  final seen = readSeen(
    ref.read(preferencesProvider).get(Settings.seenStories),
  );
  if ((seen[story.by.id] ?? 0) >= story.id) return;
  final around = {
    for (final story in ref.read(storiesProvider).value ?? const <Story>[])
      story.by.id,
    story.by.id,
  };
  await ref.change(
    Settings.seenStories,
    jsonEncode({
      for (final MapEntry(:key, :value) in seen.entries)
        if (around.contains(key)) '$key': value,
      '${story.by.id}': story.id,
    }),
  );
}

/// Somebody at a service. Null is the person who is signed in.
typedef ProfileKey = ({String trackerId, int? id});

final profileProvider = FutureProvider.autoDispose.family<Profile, ProfileKey>((
  ref,
  key,
) {
  final tracker = ref
      .watch(trackersProvider)
      .firstWhere((tracker) => tracker.id == key.trackerId);
  if (tracker is! Profiles) {
    throw TrackerException('${tracker.name} has no profiles.');
  }
  return ref
      .read(signInProvider(key.trackerId).notifier)
      .withToken((s) => (tracker as Profiles).profile(s.token, id: key.id));
});

/// What one person did lately, newest first.
final latelyProvider = FutureProvider.autoDispose
    .family<List<Story>, ProfileKey>((ref, key) async {
      final found = ref.watch(communityProvider);
      if (found == null || found.tracker.id != key.trackerId) return const [];
      return ref
          .read(signInProvider(key.trackerId).notifier)
          .withToken(
            (signIn) => found.community.stories(
              signIn.token,
              since: DateTime.now().subtract(const Duration(days: 60)),
              of: key.id ?? signIn.account.id,
            ),
          );
    });
