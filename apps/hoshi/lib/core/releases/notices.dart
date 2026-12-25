import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../database/database.dart';
import '../preferences/preferences.dart';
import '../providers.dart';
import '../tracking/accounts.dart';
import '../tracking/my_list.dart';

final malNewsProvider = Provider<MyAnimeListNews>(
  (ref) => MyAnimeListNews(ref.watch(httpClientProvider)),
);

/// What the trackers announced, newest first.
final noticesProvider = StreamProvider<List<StoredNotice>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.notices)
        ..orderBy([(t) => OrderingTerm.desc(t.at)])
        ..limit(200))
      .watch();
});

/// Where a kind of notice comes from, for showing.
String serviceOf(StoredNotice notice) =>
    notice.id.startsWith('mal:') ? 'MyAnimeList' : 'AniList';

bool wantsNotices(AppPreferences preferences) =>
    preferences.get(Settings.notifyTitles) ||
    preferences.get(Settings.notifyPeople) ||
    preferences.get(Settings.notifyNews) != NewsChoice.off;

/// Kept no longer than what came out.
const _keepFor = Duration(days: 90);

/// Asks the trackers what they announced and returns what is new.
Future<({List<StoredNotice> found, int failed})> checkForNotices(
  T Function<T>(ProviderListenable<T> provider) read,
) async {
  final preferences = read(preferencesProvider);
  final kinds = {
    if (preferences.get(Settings.notifyTitles)) NoticeKind.title,
    if (preferences.get(Settings.notifyPeople)) NoticeKind.people,
  };
  final news = preferences.get(Settings.notifyNews);
  final all = <Notice>[];
  final asked = <NoticeKind>{};
  var failed = 0;

  Future<void> ask(Set<NoticeKind> kinds, Future<List<Notice>> from) async {
    try {
      all.addAll((await from).where((notice) => kinds.contains(notice.kind)));
      asked.addAll(kinds);
    } on TrackerException catch (error) {
      failed++;
      debugPrint('No announcements: $error (${error.cause})');
    }
  }

  if (kinds.isNotEmpty) {
    for (final tracker in read(trackersProvider)) {
      if (tracker case final NoticeBoard board) {
        final provider = signInProvider(tracker.id);
        if (await read(provider.future) == null) continue;
        await ask(
          kinds,
          read(provider.notifier).withToken((s) => board.notices(s.token)),
        );
      }
    }
  }
  if (news != NewsChoice.off) {
    await ask({NoticeKind.news}, () async {
      final articles = await read(malNewsProvider).latest();
      if (news == NewsChoice.all) return articles;
      final names = <String>[];
      for (final type in MediaType.values) {
        for (final item
            in await read(myListProvider(type).future) ?? const <ListItem>[]) {
          names.addAll(item.media.titles.all);
        }
      }
      return aboutTitles(articles, names);
    }());
  }
  return (
    found: await _store(
      read(databaseProvider),
      preferences,
      read(preferencesProvider.notifier),
      all,
      asked,
    ),
    failed: failed,
  );
}

Future<List<StoredNotice>> _store(
  AppDatabase db,
  AppPreferences preferences,
  PreferencesNotifier change,
  List<Notice> all,
  Set<NoticeKind> asked,
) async {
  final now = DateTime.now();
  final oldest = now.subtract(_keepFor);
  final since = <NoticeKind, DateTime>{};
  for (final kind in asked) {
    final setting = Settings.noticesSince(kind.name);
    final start = DateTime.tryParse(preferences.get(setting));
    since[kind] = start ?? now;
    if (start == null) await change.set(setting, now.toIso8601String());
  }
  return db.transaction(() async {
    await (db.delete(
      db.notices,
    )..where((t) => t.at.isSmallerThanValue(oldest))).go();
    final known = {for (final row in await db.select(db.notices).get()) row.id};
    final fresh = <StoredNotice>[];
    for (final notice in all) {
      if (notice.at.isBefore(oldest) || !known.add(notice.id)) continue;
      // What is older than the wish to be told is only listed.
      final isNew = notice.at.isAfter(since[notice.kind]!);
      final row = await db
          .into(db.notices)
          .insertReturning(
            NoticesCompanion.insert(
              id: notice.id,
              kind: notice.kind.name,
              title: notice.title,
              body: notice.text,
              picture: Value(notice.picture?.url.toString()),
              link: Value(notice.link?.toString()),
              mediaType: Value(notice.media?.type),
              mediaId: Value(notice.media?.ids.anilist),
              at: notice.at,
              seen: Value(!isNew),
            ),
          );
      if (isNew) fresh.add(row);
    }
    return fresh;
  });
}

/// The [articles] that name one of the titles.
List<Notice> aboutTitles(List<Notice> articles, Iterable<String> names) {
  String plain(String text) =>
      ' ${text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim()} ';
  // A name such as "K" or "Air" is in every other article.
  final wanted = {
    for (final name in names)
      if (plain(name) case final plain when plain.length > 6) plain,
  };
  return [
    for (final article in articles)
      if (plain('${article.title} ${article.text}') case final text
          when wanted.any(text.contains))
        article,
  ];
}
