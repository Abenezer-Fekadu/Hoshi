import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/widgets/title_scaffold.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the bar of a title changes while scrolling down', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(420, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var opened = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: TitleScaffold(
            title: 'Moth Hour',
            cover: null,
            slivers: const [SliverToBoxAdapter(child: SizedBox(height: 4000))],
            bar: TitleBar(
              icon: Icons.menu_book_rounded,
              label: 'Continue',
              onPressed: () => opened++,
              secondary: TitleBarButton(
                icon: Icons.bookmark_rounded,
                label: 'Save',
                selected: false,
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final full = tester.getSize(find.byType(TitleBar));
    expect(full.width, greaterThan(350));
    expect(full.height, lessThan(80));
    expect(find.text('Continue'), findsOneWidget);

    final page = find.byType(CustomScrollView);
    await tester.drag(page, const Offset(0, -900));
    await tester.pumpAndSettle();
    // It says which title this is, between two round buttons.
    expect(find.text('Moth Hour'), findsWidgets);
    expect(find.byTooltip('Save'), findsOneWidget);
    expect(find.byTooltip('Back to top'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu_book_rounded));
    expect(opened, 1);

    await tester.drag(page, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to top'), findsNothing);

    await tester.drag(page, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();
    final scroll = tester.widget<CustomScrollView>(page).controller!;
    expect(scroll.offset, 0);
    expect(find.byTooltip('Back to top'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
