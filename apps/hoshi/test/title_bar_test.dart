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
    var opened = 0, asked = 0, saved = 0;
    final about = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: TitleScaffold(
            title: 'Moth Hour',
            cover: null,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 600)),
              SliverToBoxAdapter(child: SizedBox(key: about, height: 4000)),
            ],
            bar: TitleBar(
              icon: Icons.menu_book_rounded,
              label: 'Continue',
              onPressed: () => opened++,
              onInfo: () => asked++,
              infoKey: about,
              secondary: TitleBarButton(
                icon: Icons.bookmark_rounded,
                label: 'Save',
                selected: false,
                onTap: () => saved++,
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
    // On the way it is neither the one nor the other.
    double middle() => tester.getSize(find.byType(ClipRRect).last).width;
    await tester.pump();
    final before = middle();
    await tester.pump(const Duration(milliseconds: 120));
    final between = middle();
    await tester.pumpAndSettle();
    expect(between, inExclusiveRange(middle(), before));
    expect(tester.getSize(find.byType(TitleBar)).height, lessThan(full.height));
    // It says which title this is, between two round buttons.
    expect(find.text('Moth Hour'), findsWidgets);
    await tester.tap(find.byTooltip('Save'));
    expect(saved, 1);
    expect(find.byTooltip('About this title'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu_book_rounded));
    expect(opened, 1);

    await tester.drag(page, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(find.byTooltip('About this title'), findsNothing);

    await tester.drag(page, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('About this title'));
    await tester.pumpAndSettle();
    final scroll = tester.widget<CustomScrollView>(page).controller!;
    expect(asked, 1);
    // Just below the buttons in the corners.
    expect(tester.getTopLeft(find.byKey(about)).dy, closeTo(84, 1));
    expect(scroll.offset, greaterThan(0));
    expect(find.byTooltip('About this title'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
