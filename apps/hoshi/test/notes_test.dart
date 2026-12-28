import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/category_repository.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/note_repository.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/links.dart';
import 'package:hoshi/features/notes/markdown_edit.dart';
import 'package:hoshi/features/notes/note_page.dart';
import 'package:hoshi/features/notes/title_shelf.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart' show MediaIds;

import 'support/fake_tracker.dart';

const TitleKey _here = (sourceId: 's', entryId: '/a', type: MediaType.manga);
const TitleKey _there = (sourceId: 't', entryId: '/b', type: MediaType.manga);
const TitleKey _main = (
  sourceId: catalogueId,
  entryId: '7',
  type: MediaType.manga,
);

/// "a[b]c" is the text "abc" with b selected.
TextEditingValue _at(String text) {
  final start = text.indexOf('«'), end = text.indexOf('»') - 1;
  return TextEditingValue(
    text: text.replaceAll(RegExp('[«»]'), ''),
    selection: TextSelection(baseOffset: start, extentOffset: end),
  );
}

String _show(TextEditingValue value) {
  final TextEditingValue(:text, :selection) = value;
  return '${selection.textBefore(text)}«${selection.textInside(text)}»'
      '${selection.textAfter(text)}';
}

void main() {
  test('marks what is selected, and takes the marks away again', () {
    var value = wrapSelection(_at('a «b» c'), '**');
    expect(_show(value), 'a **«b»** c');
    expect(_show(wrapSelection(value, '**')), 'a «b» c');

    value = markLines(_at('x\nfi«rst\nsec»ond\ny'), '- [ ] ');
    expect(value.text, 'x\n- [ ] first\n- [ ] second\ny');
    value = markLines(value, '1. ');
    expect(value.text, 'x\n1. first\n2. second\ny');
    value = markLines(value, '1. ');
    expect(value.text, 'x\nfirst\nsecond\ny');
    expect(_show(markLines(_at('one«»'), '- ')), '- one«»');
    expect(_show(markLines(_at('«»'), '> ')), '> «»');

    expect(_show(insertLink(_at('see «this»'))), 'see [this](«https://»)');
    expect(
      _show(insertLink(_at('«https://a.example»'))),
      '[«words»](https://a.example)',
    );
  });

  test('a list goes on until an empty line', () {
    String enter(String before) {
      final old = _at('$before«»');
      return ListContinuer().formatEditUpdate(old, _at('$before\n«»')).text;
    }

    expect(enter('- one'), '- one\n- ');
    expect(enter('- [x] one'), '- [x] one\n- [ ] ');
    expect(enter('9. one'), '9. one\n10. ');
    expect(enter('- one\n- '), '- one\n');
    expect(enter('one'), 'one\n');
  });

  test('ticks the box that was tapped, also below another', () {
    const text = '- [ ] a\n  - [x] b\n```\n- [ ] no\n```\n- [ ] c';
    expect(countBoxes(text), 3);
    // Drawn from the inside out: b, a, c.
    expect(toggleBox(text, 0, checked: true), contains('- [ ] b'));
    expect(toggleBox(text, 1, checked: false), startsWith('- [x] a'));
    expect(toggleBox(text, 2, checked: false), endsWith('- [x] c'));
    expect(toggleBox(text, 2, checked: true), text);
  });

  test('a title has one note, wherever it was written', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final notes = NoteRepository(db);
    final links = LinkRepository(db);
    await notes.write(_here, 'here');
    await notes.write(_there, 'there');
    expect(await notes.read(_main), '');

    await links.set(_here, const MediaIds(anilist: 7));
    expect(await notes.read(_main), 'here');
    await links.set(_there, const MediaIds(anilist: 7));
    expect((await notes.read(_main)).split('\n\n')..sort(), ['here', 'there']);

    await notes.write(_there, 'both');
    for (final key in [_here, _there, _main]) {
      expect(await notes.read(key), 'both');
    }
    expect(await db.select(db.notes).get(), hasLength(1));
    await notes.write(_main, ' ');
    expect(await db.select(db.notes).get(), isEmpty);
  });

  group('on screen', () {
    late AppDatabase db;

    Future<void> open(WidgetTester tester, Widget page) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            databaseProvider.overrideWithValue(db),
            secretStoreProvider.overrideWithValue(MemorySecrets()),
            trackersProvider.overrideWithValue([FakeTracker()]),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.dark, Accent.vermilion),
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 1.3,
              child: child!,
            ),
            home: Scaffold(body: page),
          ),
        ),
      );
      await tester.pumpAndSettle();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      });
    }

    setUp(() => db = AppDatabase(NativeDatabase.memory()));

    testWidgets('keeps what is typed and shows it', (tester) async {
      await open(tester, const NotePage(_here, name: 'A'));
      await tester.enterText(find.byType(TextField), '# Hello\n- [ ] read it');
      await tester.pump(const Duration(seconds: 1));
      expect(await NoteRepository(db).read(_here), '# Hello\n- [ ] read it');

      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(find.text('Hello', findRichText: true), findsOneWidget);
      await tester.tap(find.byIcon(Icons.check_box_outline_blank_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_box_rounded), findsOneWidget);
      // Leaving at once keeps it too.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(await NoteRepository(db).read(_here), '# Hello\n- [x] read it');
    });

    testWidgets('the page of a title shows categories and the note', (
      tester,
    ) async {
      final categories = CategoryRepository(db);
      final cosy = await categories.create('Cosy');
      await NoteRepository(db).write(_here, '- [ ] one\n- [ ] two');
      await open(
        tester,
        const SingleChildScrollView(
          child: TitleShelf(
            _here,
            MediaEntry(id: '/a', type: MediaType.manga, title: 'A'),
          ),
        ),
      );
      expect(find.text('Your note'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.check_box_outline_blank_rounded).last);
      await tester.pumpAndSettle();
      expect(await NoteRepository(db).read(_here), '- [ ] one\n- [x] two');

      await tester.tap(find.text('Add to a category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cosy'));
      await tester.pumpAndSettle();
      expect(
        [
          for (final m in await db.select(db.categoryEntries).get())
            m.categoryId,
        ],
        [cosy],
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Edit categories'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Cosy'), findsOneWidget);
    });
  });
}
