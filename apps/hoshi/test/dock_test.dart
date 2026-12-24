import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/dock.dart';
import 'package:hoshi/app/theme.dart';
import 'package:material_ui/material_ui.dart';

const _items = [
  DockItem('One', Icons.star, Icons.star),
  DockItem('Two', Icons.star, Icons.star),
  DockItem('Three', Icons.star, Icons.star, badge: 2),
  DockItem('Four', Icons.star, Icons.star),
  DockItem('Five long name', Icons.star, Icons.star),
];

class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  var index = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Dock(
      items: _items,
      index: index,
      onSelected: (i) => setState(() => index = i),
    ),
  );
}

Future<void> _open(WidgetTester tester, {bool reduceMotion = false}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(360, 740);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.dark, Accent.vermilion),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: const Scaffold(body: _Host()),
    ),
  );
}

void main() {
  testWidgets('fits a small phone at every moment of every move', (
    tester,
  ) async {
    await _open(tester);
    // Changing course halfway must not break the layout either.
    for (final target in [4, 0, 2, 4, 1]) {
      await tester.tap(find.bySemanticsLabel(RegExp(_items[target].label)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull);
        final dock = tester.getRect(find.byType(Dock));
        expect(dock.left, greaterThanOrEqualTo(0));
        expect(dock.right, lessThanOrEqualTo(360));
      }
    }
    await tester.pumpAndSettle();
    expect(tester.state<_HostState>(find.byType(_Host)).index, 1);
  });

  testWidgets('moves at once when motion is reduced', (tester) async {
    await _open(tester, reduceMotion: true);
    await tester.tap(find.bySemanticsLabel('Two'));
    await tester.pump();
    final settled = tester.getRect(find.byType(Dock));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getRect(find.byType(Dock)), settled);
  });
}
