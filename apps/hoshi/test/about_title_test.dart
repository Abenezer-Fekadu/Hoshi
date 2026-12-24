import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/tracking/accounts.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/features/media/about_title.dart';
import 'package:hoshi/features/people/person_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import 'support/fake_tracker.dart';

const _long = 'The Exceptionally Long Name That Nobody Ever Says in Full';
const _media = CatalogMedia(
  ids: MediaIds(anilist: 1),
  type: MediaType.anime,
  titles: MediaTitles(english: _long, romaji: 'Nagai Namae'),
  score: 73,
);
const _character = Person(PersonKind.character, 1, _long);
const _voice = Person(PersonKind.staff, 2, _long);
const _details = CatalogDetails(
  media: _media,
  description: 'A story.',
  studios: [_long, _long],
  producers: [_long],
  startedOn: PartialDate(year: 2026, month: 9, day: 30),
  popularity: 1234567,
  favourites: 98765,
  rankings: ['#1 highest rated all time of all of them'],
  scores: [1, 2, 3, 4, 5, 6, 7, 80000, 9, 10],
  audience: {ListStatus.current: 1234567, ListStatus.completed: 3},
  characters: [Credit(_character, 'Main', voice: _voice)],
  staff: [Credit(_voice, _long)],
  related: [RelatedMedia('Alternative', _media)],
);

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 6000);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final database = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          secretStoreProvider.overrideWithValue(MemorySecrets()),
          trackersProvider.overrideWithValue([FakeTracker()]),
          personProvider.overrideWith(
            (ref, key) => const PersonDetails(
              person: _character,
              nativeName: _long,
              otherNames: [_long, _long],
              description: 'Someone.',
              facts: {'Blood type': _long},
              favourites: 1234567,
              voices: [Credit(_voice, 'Japanese')],
              titles: [RelatedMedia('Supporting', _media)],
            ),
          ),
        ],
        child: MaterialApp(home: child),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await database.close();
    });
  }

  // An overflow fails these by itself.
  testWidgets('everything about a title fits a small phone', (tester) async {
    await show(
      tester,
      const Scaffold(body: CustomScrollView(slivers: [AboutTitle(_details)])),
    );
    expect(find.text('1.2M'), findsWidgets);
    expect(find.text('Characters'), findsOneWidget);
    expect(find.text('Trailer'), findsNothing);
  });

  testWidgets('and so does a character', (tester) async {
    await show(
      tester,
      const PersonPage(personKey: (kind: PersonKind.character, id: 1)),
    );
    expect(find.text('Voiced by'), findsOneWidget);
    expect(find.text('Appears in'), findsOneWidget);
  });
}
