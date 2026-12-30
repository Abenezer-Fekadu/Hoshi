import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/download_notifier.dart';
import 'package:hoshi/core/downloads/downloads.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/notices.dart';
import 'package:hoshi/core/releases/notifications.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/updates/updates.dart';
import 'package:hoshi/features/news/new_units_page.dart';
import 'package:hoshi/features/settings/settings_news.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

class _News implements MyAnimeListNews {
  List<Notice> articles = [];
  bool down = false;

  @override
  Future<List<Notice>> latest() async =>
      down ? throw const TrackerException('Down') : articles;
}

class _Board extends FakeTracker implements NoticeBoard {
  List<Notice> all = [];

  @override
  Future<List<Notice>> notices(String token) async => all;
}

class _Notifications implements Notifications {
  final ended = <String>[];

  @override
  Future<void> showDownloadsEnded(int done, int failed, String names) async =>
      ended.add('$done $failed $names');

  @override
  Future<void> showDownload(DownloadStatus? status) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Notice _notice(String id, NoticeKind kind, String title, [int hours = 0]) =>
    Notice(
      id: id,
      kind: kind,
      at: DateTime.now().add(Duration(hours: hours)),
      title: title,
    );

void main() {
  late AppDatabase db;
  late _News news;
  late _Board board;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    news = _News();
    board = _Board();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        malNewsProvider.overrideWithValue(news),
        trackersProvider.overrideWithValue([board]),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
  });

  Future<void> set<T extends Object>(Setting<T> setting, T value) =>
      container.read(preferencesProvider.notifier).set(setting, value);
  Future<List<String>> check() async => [
    for (final notice in (await checkForNotices(container.read)).found)
      notice.title,
  ];

  test('only kinds that are wanted are asked for', () async {
    news.articles = [_notice('mal:1', NoticeKind.news, 'News', 1)];
    expect(wantsNotices(container.read(preferencesProvider)), isFalse);
    expect(await check(), isEmpty);
    await set(Settings.notifyNews, NewsChoice.all);
    expect(await check(), ['News']);
    expect(await check(), isEmpty); // Told once.
  });

  test('older ones are listed without a notification', () async {
    news.articles = [_notice('mal:1', NoticeKind.news, 'Old', -30)];
    await set(Settings.notifyNews, NewsChoice.all);
    expect(await check(), isEmpty);
    expect((await db.select(db.notices).get()).single.seen, isTrue);
  });

  test('titles and people are chosen apart', () async {
    await container.read(signInProvider('fake').notifier).signIn('token');
    board.all = [
      _notice('anilist:1', NoticeKind.title, 'Season 2', 1),
      _notice('anilist:2', NoticeKind.people, 'Mika liked it', 1),
    ];
    await set(Settings.notifyTitles, true);
    expect(await check(), ['Season 2']);
    await set(Settings.notifyPeople, true);
    expect(await check(), ['Mika liked it']);
  });

  test('a service that is down does not hide the others', () async {
    news.down = true;
    await set(Settings.notifyNews, NewsChoice.all);
    final result = await checkForNotices(container.read);
    expect(result.failed, 1);
    expect(result.found, isEmpty);
  });

  test('news about titles are found by name', () {
    final articles = [
      _notice('1', NoticeKind.news, "'Black Clover' Season 2 Announced"),
      _notice('2', NoticeKind.news, 'Air conditioning on sale'),
    ];
    expect(
      aboutTitles(articles, ['Black Clover', 'Air', '']).map((n) => n.id),
      ['1'],
    );
  });

  test('notifications lead to their pages', () {
    expect(notificationRoute(noticesPayload), '/new');
    expect(notificationRoute(downloadsPayload), contains('downloads'));
  });

  test('finished downloads are told once, when all are done', () async {
    final shown = _Notifications();
    var preferences = const AppPreferences();
    final notifier = DownloadNotifier(
      shown,
      () => preferences,
      pace: Duration.zero,
    );
    addTearDown(notifier.close);
    DownloadItem item(int n, DownloadState state) => DownloadItem(
      Download(
        sourceId: 's',
        entryId: 'a',
        unitId: '$n',
        type: MediaType.anime,
        unitTitle: 'Episode $n',
        state: state,
        done: 1,
        total: 4,
        bytes: 0,
        files: '',
        addedAt: DateTime(2026),
      ),
      const SavedTitle(
        sourceId: 's',
        entryId: 'a',
        type: MediaType.anime,
        name: 'Show',
        coverHeaders: '{}',
      ),
    );
    Future<void> now(List<DownloadState> states) async {
      notifier.update([
        for (final (index, state) in states.indexed) item(index, state),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    const done = DownloadState.done, running = DownloadState.running;
    const failed = DownloadState.failed;
    await now([done, DownloadState.waiting, DownloadState.waiting]);
    await now([done, running, DownloadState.waiting]);
    await now([done, done, running]);
    expect(shown.ended, isEmpty);
    await now([done, done, failed]);
    expect(shown.ended, ['1 1 Show: Episode 1\nFailed: Show: Episode 2']);

    final container = ProviderContainer(
      overrides: [
        newReleaseProvider.overrideWithValue(null),
        downloadsProvider.overrideWith(
          (ref) => Stream.value([
            item(0, done),
            item(1, DownloadState.paused),
            item(2, DownloadState.paused),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(settingsNewsProvider, (_, _) {});
    await container.pump();
    await container.read(downloadsProvider.future);
    // Nobody waits for what they paused, so nothing is marked.
    final news = container.read(settingsNewsProvider);
    expect((news.downloads, news.words, news.count), (null, null, 0));
    expect(news.resting, '2 paused');

    preferences = preferences.having(Settings.notifyDownloadsEnd, false);
    await now([done, done, running]);
    await now([done, done, done]);
    expect(shown.ended, hasLength(1));

    final status = DownloadNotifier.describe([item(3, running)], 2);
    expect(status.title, 'Downloading Show');
    expect((status.text, status.progress), ('Episode 3, 2 more', .25));
  });
}
