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
import 'package:hoshi/features/browse/browse_page.dart';
import 'package:hoshi/features/extensions/extension_page.dart';
import 'package:hoshi/features/extensions/extensions_page.dart';
import 'package:hoshi/features/history/history_page.dart';
import 'package:hoshi/features/home/home_page.dart';
import 'package:hoshi/features/lists/list_picker.dart';
import 'package:hoshi/features/settings/pages/extension_settings.dart';
import 'package:hoshi/features/settings/settings_topic.dart';
import 'package:hoshi/features/statistics/statistics_page.dart';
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

  testWidgets('the back gesture closes only the page on top', (tester) async {
    final container = await open(tester);
    final router = container.read(routerProvider)..go(Routes.extension('moon'));
    await tester.pumpAndSettle();
    router.push(Routes.findIn('moon')).ignore();
    await tester.pumpAndSettle();
    router.push(Routes.statistics).ignore();
    await tester.pumpAndSettle();

    // As Android 14 and later tell it.
    Future<void> send(String method, [Object? arguments]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/backgesture',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) {},
      );
      await tester.pump();
    }

    Future<void> back() async {
      final at = {
        'touchOffset': [5.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      };
      await send('startBackGesture', at);
      await send('updateBackGestureProgress', {...at, 'progress': .5});
      await send('commitBackGesture');
      await tester.pumpAndSettle();
    }

    await back();
    expect(find.byType(StatisticsPage), findsNothing);
    expect(find.byType(BrowsePage), findsOneWidget);
    await back();
    expect(find.byType(BrowsePage), findsNothing);
    expect(find.byType(ExtensionPage).hitTestable(), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('offline mode has the bar at the top too', (tester) async {
    final container = await open(
      tester,
      preferences: const AppPreferences().having(Settings.offline, true),
    );
    expect(find.text('Offline mode'), findsOneWidget);
    container
        .read(preferencesProvider.notifier)
        .set(Settings.incognito, true)
        .ignore();
    await tester.pumpAndSettle();
    // Side by side, each ends on its own.
    expect(find.text('Incognito'), findsOneWidget);
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    expect(container.read(preferencesProvider).get(Settings.offline), false);
    expect(find.text('Incognito mode'), findsOneWidget);
    expect(find.text('Offline mode'), findsNothing);
  });

  testWidgets('back from the installed extensions is the settings', (
    tester,
  ) async {
    final container = await open(tester);
    container
        .read(routerProvider)
        .go(Routes.settingsOf(SettingsTopic.extensions));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Installed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Installed'));
    await tester.pumpAndSettle();
    expect(find.byType(ExtensionsPage).hitTestable(), findsOneWidget);
    // And from the page of one of them it is the list again.
    Routes.openExtension(tester.element(find.byType(ExtensionsPage)), 'moon');
    await tester.pumpAndSettle();
    expect(find.byType(ExtensionPage).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ExtensionPage), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ExtensionSettingsPage).hitTestable(), findsOneWidget);
  });

  testWidgets('the button of the open page does something more', (
    tester,
  ) async {
    final container = await open(tester);
    MediaType type() =>
        container.read(preferencesProvider).get(Settings.mediaType);
    Future<void> tap(String page) async {
      await tester.tap(find.bySemanticsLabel(RegExp('^$page')).last);
      await tester.pumpAndSettle();
    }

    final before = type();
    await tap('Home');
    expect(type(), isNot(before));

    // Straight after coming here it does nothing.
    await tap('Settings');
    await tap('Settings');
    expect(container.read(preferencesProvider).get(Settings.incognito), false);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 750)),
    );
    await tap('Settings');
    expect(container.read(preferencesProvider).get(Settings.incognito), true);
    expect(find.text('Incognito mode'), findsOneWidget);
    // What is read or watched has the screen for itself.
    const TitleKey key = (sourceId: 's', entryId: '/a', type: MediaType.manga);
    final router = container.read(routerProvider);
    router.push(Routes.unit(key, '1')).ignore();
    await tester.pumpAndSettle();
    expect(find.textContaining('Incognito'), findsNothing);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Incognito mode'), findsOneWidget);
    await tester.tap(find.text('Turn off'));
    await tester.pumpAndSettle();
    expect(container.read(preferencesProvider).get(Settings.incognito), false);
    expect(find.text('Incognito mode'), findsNothing);

    // From further down it leads to the top first.
    await tester.drag(
      find.byType(SingleChildScrollView).hitTestable().first,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).hitTestable().first,
      const Offset(0, 60),
    );
    await tester.pumpAndSettle();
    await tap('Settings');
    expect(container.read(preferencesProvider).get(Settings.incognito), false);
    await tap('Settings');
    expect(container.read(preferencesProvider).get(Settings.incognito), true);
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

    final tracker = container.read(trackersProvider).single;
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
