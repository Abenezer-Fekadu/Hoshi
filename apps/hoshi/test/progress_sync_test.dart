import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/finished_titles.dart';
import 'package:hoshi/core/tracking/links.dart';
import 'package:hoshi/core/tracking/progress_sync.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

const _key = (sourceId: 's', entryId: 'show', type: MediaType.anime);
const _entry = MediaEntry(id: 'show', type: MediaType.anime, title: 'Show');

void main() {
  late FakeTracker tracker;
  late MemorySecrets secrets;
  late ProviderContainer container;

  setUp(() async {
    tracker = FakeTracker();
    secrets = MemorySecrets();
    final database = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        secretStoreProvider.overrideWithValue(secrets),
        trackersProvider.overrideWithValue([tracker]),
      ],
    );
    addTearDown(database.close);
    addTearDown(container.dispose);
    await container.read(signInProvider('fake').notifier).signIn('token');
    await container
        .read(linkRepositoryProvider)
        .set(_key, const MediaIds(anilist: 7));
  });

  Future<void> finish(double? number) async {
    await container
        .read(libraryRepositoryProvider)
        .saveProgress(
          key: _key,
          entry: _entry,
          unit: MediaUnit(id: 'u$number', title: 'Episode', number: number),
          position: 9,
          total: 10,
          completed: true,
        );
    await pumpEventQueue();
  }

  Future<int> waiting() =>
      container.read(progressSyncProvider).watchPending().first;

  test('finishing an episode updates the list, once', () async {
    await finish(1);
    await finish(1);
    expect(tracker.progress[7], 1);
    expect(tracker.saves, 1);
    expect(await waiting(), 0);
  });

  test('what was finished offline is sent later, in one go', () async {
    tracker.failure = const TrackerException('Offline', temporary: true);
    await finish(1);
    await finish(2);
    expect(await waiting(), 1);

    tracker.failure = null;
    await container.read(progressSyncProvider).send();
    expect(tracker.progress[7], 2);
    expect(tracker.saves, 1);
    expect(await waiting(), 0);
  });

  test('the end of a title asks for a score', () async {
    FinishedTitle? asked() =>
        container.read(finishedTitleProvider.notifier).take();
    await finish(11);
    expect(asked(), isNull);
    await finish(12);
    expect(tracker.lastChange?.status, ListStatus.completed);
    expect(asked(), (type: MediaType.anime, id: 7));
  });

  test('a title stays where it is when the person wants that', () async {
    final preferences = container.read(preferencesProvider.notifier);
    await preferences.set(Settings.completeAlone, false);
    await finish(11);
    await finish(12);
    expect(tracker.progress[7], 12);
    expect(tracker.lastChange?.status, isNot(ListStatus.completed));
    expect(container.read(finishedTitleProvider)?.id, 7);

    // Nothing was finished when it is taken back.
    await container.read(progressSyncProvider).takeBack(_key, 12, seen: 12);
    expect(container.read(finishedTitleProvider), isNull);

    await preferences.set(Settings.rateFinished, false);
    await finish(12);
    expect(container.read(finishedTitleProvider), isNull);
  });

  test('a list that is further along is left alone', () async {
    tracker.progress[7] = 5;
    await finish(2);
    expect(tracker.progress[7], 5);
    expect(await waiting(), 0);
  });

  test('half chapters and ones without a number do not count', () async {
    await finish(3.5);
    expect(tracker.progress[7], 3);
    await finish(null);
    expect(tracker.saves, 1);
  });

  test('an update that is refused for good does not block others', () async {
    tracker.failure = const TrackerException('No such title');
    await finish(1);
    expect(await waiting(), 0);
  });

  test('a refused sign-in signs out and keeps what is waiting', () async {
    tracker.failure = const TrackerException('Ended', signedOut: true);
    await finish(1);
    expect(container.read(signInProvider('fake')).value, isNull);
    expect(secrets.values, isEmpty);
    expect(await waiting(), 1);
  });

  test('signing out forgets what is waiting', () async {
    tracker.failure = const TrackerException('Offline', temporary: true);
    await finish(1);
    await container.read(signInProvider('fake').notifier).signOut();
    expect(await waiting(), 0);
  });

  test('asks for each title once, if wanted', () async {
    final preferences = container.read(preferencesProvider.notifier);
    await preferences.set(Settings.askToUpdate, true);
    await finish(2);
    await finish(1);
    expect(tracker.saves, 0);
    final question = container.read(updateQuestionProvider.notifier).take()!;
    expect((question.link.anilistId, question.progress), (7, 2));
    final sync = container.read(progressSyncProvider);
    await sync.answer(question, update: true);
    expect(tracker.progress[7], 2);
    await finish(3);
    expect(tracker.progress[7], 3);
    expect(container.read(updateQuestionProvider), isNull);

    await preferences.forgetUpdateAnswers();
    await finish(4);
    expect(container.read(updateQuestionProvider), isNotNull);
    await sync.answer(question, update: false);
    container.read(updateQuestionProvider.notifier).take();
    await finish(5);
    expect(tracker.progress[7], 3);
    expect(container.read(updateQuestionProvider), isNull);
  });

  group('what was not finished after all', () {
    Future<void> takeBack(int number, {int seen = 0}) async {
      await container
          .read(progressSyncProvider)
          .takeBack(_key, number, seen: seen);
      await pumpEventQueue();
    }

    test('sets the list back, and off it when nothing is left', () async {
      await finish(1);
      await finish(2);
      await takeBack(2, seen: 2);
      expect(tracker.progress[7], 1);
      await takeBack(1, seen: 1);
      expect(tracker.removals, 1);
      expect(tracker.progress, isEmpty);
    });

    test('undoes a slip that skipped many', () async {
      tracker.progress[7] = 3;
      await finish(9);
      await takeBack(9, seen: 9);
      expect(tracker.progress[7], 3);
    });

    test('goes back over several at once', () async {
      tracker.progress[7] = 8;
      await takeBack(5, seen: 8);
      expect(tracker.progress[7], 4);
    });

    test('leaves a list alone that has moved on elsewhere', () async {
      tracker.progress[7] = 11;
      await takeBack(5, seen: 5);
      expect(tracker.progress[7], 11);
    });

    test('works offline, together with what is finished after', () async {
      tracker.progress[7] = 5;
      tracker.failure = const TrackerException('Offline', temporary: true);
      await takeBack(3, seen: 5);
      await finish(3);
      expect(await waiting(), 1);
      tracker.failure = null;
      await container.read(progressSyncProvider).send();
      expect(tracker.progress[7], 3);
      expect(await waiting(), 0);

      // Finished and taken back before anybody heard of it.
      tracker.failure = const TrackerException('Offline', temporary: true);
      await finish(4);
      await finish(5);
      await takeBack(5, seen: 3);
      tracker.failure = null;
      await container.read(progressSyncProvider).send();
      expect(tracker.progress[7], 4);
    });

    test('is not sent when lists are left alone', () async {
      tracker.progress[7] = 5;
      final preferences = container.read(preferencesProvider.notifier);
      await preferences.set(Settings.askToUpdate, true);
      await finish(6);
      await takeBack(6, seen: 5);
      expect(container.read(updateQuestionProvider), isNull);
      await preferences.set(Settings.updateLists, false);
      await takeBack(5, seen: 5);
      expect(tracker.progress[7], 5);
    });
  });

  test('chapter 0 counts only if wanted', () async {
    await finish(0.5);
    expect(tracker.saves, 0);
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.trackZero, true);
    await finish(0);
    expect(tracker.saves, 1);
  });

  test('can be switched off', () async {
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.updateLists, false);
    await finish(1);
    expect(tracker.saves, 0);
    expect(await waiting(), 0);
  });
}
