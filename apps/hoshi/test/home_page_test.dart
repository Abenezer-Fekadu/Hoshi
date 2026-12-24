import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/features/home/home_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

ListItem _item(int id, ListStatus status, int progress) => ListItem(
  CatalogMedia(
    ids: MediaIds(anilist: id),
    type: MediaType.anime,
    titles: MediaTitles(english: 'Show $id'),
    unitCount: 12,
  ),
  ListEntry(id: id, status: status, progress: progress),
);

void main() {
  late FakeTracker tracker;

  /// On a small phone with large text, where things stop fitting first.
  Future<void> open(WidgetTester tester, {required bool signedIn}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    final secrets = MemorySecrets();
    if (signedIn) {
      secrets.values['signIn.fake'] = '{"token":"t","id":1,"name":"Tester"}';
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          secretStoreProvider.overrideWithValue(secrets),
          trackersProvider.overrideWithValue([tracker]),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.3,
            child: child!,
          ),
          home: const Scaffold(body: HomePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Lets the database streams close before the test ends.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await database.close();
    });
  }

  setUp(() => tracker = FakeTracker());

  testWidgets('invites somebody who is not signed in', (tester) async {
    await open(tester, signedIn: false);
    expect(find.text('Connect Fake'), findsOneWidget);
  });

  testWidgets('shows the lists of somebody who is', (tester) async {
    tracker.items = [
      _item(1, ListStatus.current, 4),
      _item(2, ListStatus.planning, 0),
    ];
    await open(tester, signedIn: true);
    expect(find.text('Connect Fake'), findsNothing);
    expect(find.text('Watching'), findsOneWidget);
    expect(find.text('4 of 12'), findsOneWidget);
    expect(find.text('Planning'), findsOneWidget);
  });

  testWidgets('a list that does not load can be tried again', (tester) async {
    tracker.failure = const TrackerException('AniList is away');
    await open(tester, signedIn: true);
    expect(find.text('AniList is away'), findsOneWidget);
    tracker
      ..failure = null
      ..items = [_item(1, ListStatus.current, 4)];
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Watching'), findsOneWidget);
  });
}
