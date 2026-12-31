import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/open_unit.dart';
import 'package:hoshi/features/reader/chapter_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

void main() {
  final units = [
    for (var i = 1; i <= 234; i++)
      MediaUnit(
        id: '$i',
        title: i == 40 ? 'Chapter 40: The Long Night' : 'Chapter $i',
        number: i.toDouble(),
      ),
  ];

  test('chapters are found by number and by name', () {
    List<String> found(String words) => [
      for (final i in findChapters(units, words)) units[i].id,
    ];
    expect(found(''), hasLength(234));
    expect(found('23'), ['23', '230', '231', '232', '233', '234']);
    expect(found('night long'), ['40']);
    expect(found('nothing'), isEmpty);
    expect(spanOfChapters(units.take(25)), '1–25');
  });

  testWidgets('the list has groups, a search and an order', (tester) async {
    tester.view
      ..physicalSize = const Size(420, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final entry = MediaEntry(id: 't', title: 'T', type: MediaType.manga);
    MediaUnit? opened;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: Scaffold(
            body: ChapterList(
              OpenUnit(
                key: (sourceId: 's', entryId: 't', type: MediaType.manga),
                details: MediaDetails(entry: entry, units: units),
                index: 99,
                resumeAt: 0,
              ),
              onOpen: (unit) => opened = unit,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chapter 100'), findsOneWidget);
    expect(find.text('You are reading this'), findsOneWidget);

    await tester.tap(find.text('All chapters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1–25'));
    await tester.pumpAndSettle();
    expect(find.text('Chapter 1'), findsOneWidget);
    expect(find.text('Chapter 100'), findsNothing);

    await tester.tap(find.byTooltip('Begin with the last chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Chapter 25'), findsOneWidget);
    expect(find.text('Chapter 1'), findsNothing);

    await tester.tap(find.byTooltip('To the chapter you are reading'));
    await tester.pumpAndSettle();
    expect(find.text('76–100'), findsOneWidget);
    expect(find.text('Chapter 100'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'night');
    await tester.pumpAndSettle();
    expect(find.text('1 of 234'), findsOneWidget);
    await tester.tap(find.text('Chapter 40: The Long Night'));
    expect(opened?.id, '40');
    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pumpAndSettle();
    expect(find.text('No chapter like that'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
