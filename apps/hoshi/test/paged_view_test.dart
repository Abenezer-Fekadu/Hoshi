import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/features/reader/paged_view.dart';
import 'package:hoshi/features/reader/reader_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

void main() {
  testWidgets('stepping back from the end returns to the last page', (
    tester,
  ) async {
    final controller = ReaderController(count: 3, page: 1);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PagedView(
          controller: controller,
          pages: [
            for (var i = 0; i < 3; i++) RemoteFile(Uri.parse('http://x/$i')),
          ],
          rightToLeft: true,
          end: const Text('The end'),
        ),
      ),
    );
    Future<void> step(int by) async {
      controller.step(by);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await step(1);
    expect(controller.page, 2);
    expect(find.text('The end'), findsNothing);
    await step(1);
    expect(find.text('The end'), findsOneWidget);
    expect(controller.atEnd.value, isTrue);
    await step(-1);
    expect(controller.page, 2);
    expect(find.text('The end'), findsNothing);
    await step(-1);
    expect(controller.page, 1);
  });
}
