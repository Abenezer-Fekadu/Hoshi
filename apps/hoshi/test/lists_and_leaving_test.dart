import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/app.dart';
import 'package:hoshi/app/router.dart';
import 'package:hoshi/core/category_repository.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/sign_in_return.dart';
import 'package:hoshi/features/history/history_page.dart';
import 'package:hoshi/features/home/home_page.dart';
import 'package:hoshi/features/lists/list_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import 'support/fake_tracker.dart';

/// The whole app, with nobody signed in.
void main() {
  late AppDatabase database;
  late MemorySecrets secrets;

  Future<ProviderContainer> open(
    WidgetTester tester, {
    AppPreferences preferences = const AppPreferences(),
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    database = AppDatabase(NativeDatabase.memory());
    secrets = MemorySecrets();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        secretStoreProvider.overrideWithValue(secrets),
        trackersProvider.overrideWithValue([FakeTracker()]),
        initialPreferencesProvider.overrideWithValue(
          preferences.having(Settings.checkForUpdates, false),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const HoshiApp()),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump(const Duration(seconds: 1));
      await database.close();
    });
    return container;
  }

  testWidgets('back goes home first, and leaves on the second press', (
    tester,
  ) async {
    var left = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') left++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final container = await open(tester);
    final router = container.read(routerProvider);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    router.go(Routes.history);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage).hitTestable(), findsOneWidget);
    await back();
    expect(find.byType(HomePage).hitTestable(), findsOneWidget);
    expect(find.text('Press back again to exit'), findsNothing);

    await back();
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(left, 0);
    // On top of Home there is something else to close first.
    router.push(Routes.statistics).ignore();
    await tester.pumpAndSettle();
    await back();
    expect(left, 0);
    await back();
    expect(left, 1);
  });

  testWidgets('a title of an extension can be put in a list of its own', (
    tester,
  ) async {
    final container = await open(
      tester,
      preferences: const AppPreferences()
          .having(Settings.mediaType, MediaType.manga)
          .having(Settings.homeLayout, HomeLayout.tabs),
    );
    const TitleKey key = (sourceId: 's', entryId: '/a', type: MediaType.manga);
    showListPicker(
      tester.element(find.byType(HomePage)),
      key,
      const MediaEntry(id: '/a', type: MediaType.manga, title: 'Moon Cats'),
    ).ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Weekend');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('1 title'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Weekend 1'), findsOneWidget);
    expect(find.text('Moon Cats'), findsOneWidget);
    // It is in the list, and nowhere else.
    expect(
      await tester.runAsync(
        () => container
            .read(libraryRepositoryProvider)
            .watchLibrary(MediaType.manga)
            .first,
      ),
      isEmpty,
    );
    expect(container.read(categoriesProvider).value, hasLength(1));
  });

  testWidgets('coming back from the browser signs in, but only when asked', (
    tester,
  ) async {
    final container = await open(tester);
    final router = container.read(routerProvider);
    Future<void> arrive(String link) async {
      router.go(link);
      await tester.pumpAndSettle();
    }

    await arrive('hoshi://fake#access_token=stranger');
    expect(secrets.values, isEmpty);
    expect(find.byType(HomePage).hitTestable(), findsOneWidget);

    final tracker = container.read(mainTrackerProvider);
    final signIn = container.read(signInReturnProvider.notifier);
    await signIn.begin(tracker);
    // Another service was not asked.
    await arrive('hoshi://other?code=stranger');
    expect(find.textContaining('did not let Hoshi in'), findsNothing);
    await arrive('hoshi://fake#error=access_denied');
    expect(find.textContaining('did not let Hoshi in'), findsOneWidget);
    expect(secrets.values, isEmpty);

    await signIn.begin(tracker);
    await arrive('hoshi://fake#access_token=mine&token_type=Bearer');
    expect(secrets.values.values.single, contains('access_token=mine'));
    expect(find.text('Welcome, Tester'), findsOneWidget);
  });
}
