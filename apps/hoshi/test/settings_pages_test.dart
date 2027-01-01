import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/app.dart';
import 'package:hoshi/app/card_style.dart';
import 'package:hoshi/app/router.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/brake.dart';
import 'package:hoshi/core/net/data_saver.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/video_choice.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/widgets/card_carousel.dart';
import 'package:hoshi/core/widgets/floating.dart';
import 'package:hoshi/core/widgets/fold.dart';
import 'package:hoshi/core/widgets/motion.dart';
import 'package:hoshi/features/details/unit_blocks.dart';
import 'package:hoshi/features/history/history_page.dart';
import 'package:hoshi/features/search/search_page.dart';
import 'package:hoshi/features/settings/pages/movement_settings.dart';
import 'package:hoshi/features/settings/settings_page.dart';
import 'package:hoshi/features/settings/settings_topic.dart';
import 'package:hoshi/features/settings/settings_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_tracker.dart';

Future<ProviderContainer> _open(
  WidgetTester tester, {
  AppPreferences preferences = const AppPreferences(),
  Size size = const Size(400, 800),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  addTearDown(() {
    Motion.pace = Pace.normal;
    Thrift.isOn = false;
  });
  final database = AppDatabase(NativeDatabase.memory());
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      databaseProvider.overrideWithValue(database),
      secretStoreProvider.overrideWithValue(MemorySecrets()),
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

/// Chooses with the switch at the top of a page.
Future<void> openPart(WidgetTester tester, String name) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(PillSwitch<String>),
          matching: find.text(name),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

/// Opens what is folded.
Future<void> openSections(WidgetTester tester) async {
  final closed = find.descendant(
    of: find.byType(SettingsSection),
    matching: find.byWidgetPredicate((w) => w is FoldArrow && !w.open),
  );
  for (var left = 20; closed.evaluate().isNotEmpty; left--) {
    expect(left, isPositive, reason: 'a section does not open');
    await tester.tap(closed.first);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('every page of settings fits a small phone, with icons', (
    tester,
  ) async {
    final container = await _open(
      tester,
      size: const Size(320, 6000),
      preferences: const AppPreferences().having(Settings.textSize, 1.35),
    );
    for (final topic in SettingsTopic.values) {
      container.read(routerProvider).go(Routes.settingsOf(topic));
      await tester.pumpAndSettle();
      final page = tester.widget<SettingsScaffold>(
        find.byType(SettingsScaffold),
      );
      for (final part in page.parts?.keys ?? ['']) {
        if (part.isNotEmpty) await openPart(tester, part);
        final reason = '${topic.name} $part';
        for (final section in tester.widgetList<SettingsSection>(
          find.byType(SettingsSection),
        )) {
          expect(
            section.title == null || section.sign != null,
            isTrue,
            reason: '$reason ${section.title}',
          );
        }
        await openSections(tester);
        expect(tester.takeException(), isNull, reason: reason);
        final rows = find.descendant(
          of: find.byType(SettingsSection),
          matching: find.byWidgetPredicate(
            (w) =>
                w is ListTile && w.leading == null ||
                w is SwitchListTile && w.secondary == null ||
                w is ControlRow && w.icon == null,
          ),
        );
        expect(rows, findsNothing, reason: reason);
        expect(find.byType(SettingsSection), findsWidgets, reason: reason);
      }
    }
  });

  testWidgets('every page of settings is listed', (tester) async {
    await _open(
      tester,
      size: const Size(400, 1700),
    ).then((container) => container.read(routerProvider).go(Routes.settings));
    await tester.pumpAndSettle();
    for (final topic in SettingsTopic.values) {
      expect(
        find.descendant(
          of: find.byType(SettingsPage),
          matching: find.widgetWithText(ListTile, topic.title).hitTestable(),
        ),
        findsOneWidget,
        reason: topic.name,
      );
    }
  });

  testWidgets('a note opens when somebody wants to know', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SettingsSection('Title', [Text('Row')], note: 'A long note'),
        ),
      ),
    );
    expect(find.text('A long note'), findsNothing);
    await tester.tap(find.byTooltip('More about this'));
    await tester.pumpAndSettle();
    expect(find.text('A long note'), findsOneWidget);
  });

  testWidgets('styles are chosen by swiping, and all at once by level', (
    tester,
  ) async {
    final container = await _open(tester, size: const Size(400, 2400));
    T now<T extends Object>(Setting<T> setting) =>
        container.read(preferencesProvider).get(setting);
    container
        .read(routerProvider)
        .go(Routes.settingsOf(SettingsTopic.appearance));
    await tester.pumpAndSettle();
    await openPart(tester, 'Cards');
    await tester.fling(find.byType(PageView).first, const Offset(-300, 0), 900);
    await tester.pumpAndSettle();
    expect(now(Settings.posterStyle), PosterStyle.over);
    await tester.tap(find.text('Square'));
    await tester.pumpAndSettle();
    expect(now(Settings.posterShape), PosterShape.square);
    await tester.tap(find.bySemanticsLabel(FeatureStyle.ink.label).last);
    await tester.pumpAndSettle();
    expect(now(Settings.featureStyle), FeatureStyle.ink);
    await container.read(preferencesProvider.notifier).reset();
    await tester.pumpAndSettle();
    expect(find.text(PosterStyle.below.label), findsOneWidget);
    expect(now(Settings.posterStyle), PosterStyle.below);

    await openPart(tester, 'Movement');
    await tester.tap(find.text('Few'));
    await tester.pumpAndSettle();
    expect(now(Settings.glow), false);
    expect(
      EffectLevel.of(container.read(preferencesProvider)),
      EffectLevel.few,
    );
    expect(find.text('Glow behind pages'), findsNothing);
    await openSections(tester);
    await tester.tap(find.text('Glow behind pages'));
    await tester.pumpAndSettle();
    expect(EffectLevel.of(container.read(preferencesProvider)), isNull);
    await tester.tap(find.text('Swift'));
    await tester.pumpAndSettle();
    expect(Motion.glide, lessThan(const Duration(milliseconds: 200)));
    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();
    expect(now(Settings.reduceMotion), true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long list opens where somebody is', (tester) async {
    Widget list(int count) => MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          slivers: [
            UnitBlocks<int>(
              items: [for (var i = 1; i <= count; i++) i],
              size: 50,
              isCurrent: (number) => number == 73,
              label: (numbers) => '${numbers.first} to ${numbers.last}',
              sliver: (numbers) => SliverList.builder(
                itemCount: numbers.length,
                itemBuilder: (_, index) => Text('Number ${numbers[index]}'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(list(120));
    expect(find.text('Number 1'), findsNothing);
    expect(find.text('Number 51'), findsOneWidget);
    await tester.tap(find.text('51 to 100'));
    await tester.pumpAndSettle();
    expect(find.text('101 to 120'), findsOneWidget);
    await tester.tap(find.text('1 to 50'));
    await tester.pumpAndSettle();
    expect(find.text('Number 1'), findsOneWidget);
    // No second block for a handful.
    await tester.pumpWidget(list(58));
    expect(find.text('51 to 58'), findsNothing);
  });

  testWidgets('keys lead to the main pages and the search', (tester) async {
    await _open(tester);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.digit3);
    expect(find.byType(HistoryPage).hitTestable(), findsOneWidget);
    await press(LogicalKeyboardKey.comma);
    expect(find.byType(SettingsPage).hitTestable(), findsOneWidget);
    await press(LogicalKeyboardKey.keyK);
    expect(find.byType(SearchPage).hitTestable(), findsOneWidget);
  });

  testWidgets('large cards fit in every style, also with large text', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    for (final style in FeatureStyle.values) {
      for (final scale in [1.0, 1.35]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(
              Brightness.dark,
              Accent.own,
              style: CardStyle(feature: style),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: CardCarousel(
                count: 2,
                itemBuilder: (index, drift) => FeatureCard(
                  title: 'A title that needs more than one line $index',
                  subtitle: 'TV, 2024',
                  cover: null,
                  drift: drift,
                  label: 'card',
                  onTap: () {},
                  footer: const SizedBox(height: 48, child: Text('86%')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$style $scale');
        expect(find.textContaining('A title'), findsWidgets);
      }
    }
  });

  test('the data saver knows smaller covers and smaller videos', () {
    addTearDown(() => Thrift.isOn = false);
    String? lighter(String url) => Thrift.lighter(Uri.parse(url))?.toString();
    expect(
      lighter('https://s4.anilist.co/file/a/cover/large/bx1.jpg'),
      'https://s4.anilist.co/file/a/cover/medium/bx1.jpg',
    );
    expect(
      lighter('https://cdn.myanimelist.net/images/anime/4/19644l.jpg'),
      'https://cdn.myanimelist.net/images/anime/4/19644.jpg',
    );
    expect(lighter('https://example.org/large/1l.jpg'), isNull);

    const best = AppPreferences();
    final lowest = best.having(Settings.videoQuality, VideoQuality.small);
    expect(qualityFor(best, 'x'), VideoQuality.best);
    Thrift.isOn = true;
    expect(qualityFor(best, 'x'), VideoQuality.p480);
    expect(qualityFor(lowest, 'x'), VideoQuality.small);
  });

  test('downloads together stay under the speed that was set', () async {
    var now = DateTime(2026);
    final brake = Brake(
      now: () => now,
      wait: (time) async => now = now.add(time),
    );
    final begin = now;
    for (var i = 0; i < 20; i++) {
      await brake.pass(100000, 500000);
    }
    expect(now.difference(begin), const Duration(seconds: 4));
    // Time that passes anyway counts.
    now = now.add(const Duration(seconds: 5));
    final later = now;
    await brake.pass(500000, 500000);
    expect(now.difference(later), const Duration(seconds: 1));
    await brake.pass(1 << 30, 0);
    expect(now.difference(later), const Duration(seconds: 1));
  });
}
