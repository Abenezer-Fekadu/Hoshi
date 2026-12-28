import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/releases.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/features/news/new_units_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import 'support/fake_tracker.dart';

void main() {
  testWidgets('shows what came out, and only marks it when it is looked at', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    final now = DateTime.now();
    for (final type in MediaType.values) {
      await db
          .into(db.releases)
          .insert(
            ReleasesCompanion.insert(
              type: type,
              sourceId: 's',
              entryId: type.name,
              name: 'A ${type.name}',
              label: 'New one',
              foundAt: now,
            ),
          );
    }
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(MemorySecrets()),
        trackersProvider.overrideWithValue([FakeTracker()]),
      ],
    );
    // Looked a moment ago, so the page does not begin with that.
    await container
        .read(preferencesProvider.notifier)
        .set(
          Settings.lastCheck,
          '${CheckResult(now, found: 2, failed: 0)}',
        );
    container.listen(unseenProvider, (_, _) {});

    Future<void> show({required bool visible}) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildTheme(Brightness.dark, Accent.vermilion),
            home: TickerMode(
              enabled: visible,
              child: const Scaffold(body: NewUnitsPage(main: true)),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    await show(visible: true);
    expect(find.text('A anime'), findsOneWidget);
    expect(find.text('Latest 2'), findsOneWidget);
    expect(container.read(unseenProvider), 0);

    await tester.tap(find.text('Manga'));
    await tester.pumpAndSettle();
    expect(find.text('A anime'), findsNothing);
    expect(find.text('A manga'), findsOneWidget);

    // Another screen is in front.
    await show(visible: false);
    await db
        .into(db.releases)
        .insert(
          ReleasesCompanion.insert(
            type: MediaType.manga,
            sourceId: 's',
            entryId: 'later',
            name: 'Later',
            label: 'New one',
            foundAt: now,
            seen: const Value(false),
          ),
        );
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(unseenProvider), 1);
    await show(visible: true);
    expect(container.read(unseenProvider), 0);
    expect(find.text('Latest 1'), findsOneWidget);

    await tester.tap(find.text('Calendar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Month'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Later'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
    await db.close();
  });
}
