import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/features/settings/pages/reader_settings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the space between pages can be chosen for each layout', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 3000);
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialPreferencesProvider.overrideWithValue(
          const AppPreferences()
              .having(Settings.readerLayout, ReaderLayout.strip)
              .having(Settings.readerDirection, ReaderDirection.down),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: ReaderSettings())),
        ),
      ),
    );
    T now<T extends Object>(Setting<T> setting) =>
        container.read(preferencesProvider).get(setting);
    await tester.tap(find.text('Small'));
    await tester.pumpAndSettle();
    expect(now(Settings.stripGap), 12);
    await tester.tap(find.text('Wide'));
    await tester.pumpAndSettle();
    expect(now(Settings.stripWidth), 1100);

    await tester.tap(find.text('Flowing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thin'));
    await tester.pumpAndSettle();
    expect(now(Settings.flowingGap), 6);
    expect(now(Settings.stripGap), 12);
    expect(tester.takeException(), isNull);
  });
}
