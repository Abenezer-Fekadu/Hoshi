import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/browse/browse_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

/// Two pages of anime. Page two fails until [healthy] is set.
class FakeSource implements MediaSource {
  FakeSource(this.name);

  final String name;
  bool healthy = true;

  @override
  Future<MediaPage> browse(
    SourceListing listing,
    MediaType type,
    int page,
  ) async {
    if (page == 2 && !healthy) throw const SourceException('Site is down');
    return MediaPage(
      entries: [
        MediaEntry(id: '$page', type: type, title: '$name title $page'),
      ],
      hasNextPage: page == 1,
    );
  }

  @override
  Future<MediaPage> search(String query, MediaType type, int page) async =>
      const MediaPage(entries: [], hasNextPage: false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

InstalledExtension extension(String id) => InstalledExtension(
  Extension(
    id: id,
    manifest:
        '{"id":"$id","name":"$id","version":1,"apiVersion":1,'
        '"language":"en","types":["anime"],"hosts":[]}',
    script: '',
    repositoryUrl: '',
    settings: '{}',
    enabled: true,
  ),
);

Future<void> open(WidgetTester tester, Map<String, FakeSource> sources) async {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        installedExtensionsProvider.overrideWith(
          (ref) => Stream.value(sources.keys.map(extension).toList()),
        ),
        sourceProvider.overrideWith((ref, id) async => sources[id]!),
      ],
      child: const MaterialApp(home: Scaffold(body: BrowsePage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without extensions it says how to get one', (tester) async {
    await open(tester, {});
    expect(find.text('Get extensions'), findsOneWidget);
  });

  testWidgets('loads further pages, and can retry one that failed', (
    tester,
  ) async {
    final source = FakeSource('solo')..healthy = false;
    await open(tester, {'solo': source});
    expect(find.text('solo title 1'), findsOneWidget);
    expect(find.text('Site is down'), findsOneWidget);
    source.healthy = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('solo title 1'), findsOneWidget);
    expect(find.text('solo title 2'), findsOneWidget);
  });

  testWidgets('several sources are shown together, then one by one', (
    tester,
  ) async {
    await open(tester, {'one': FakeSource('one'), 'two': FakeSource('two')});
    expect(find.text('one title 1'), findsOneWidget);
    expect(find.text('two title 1'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'two'));
    await tester.pumpAndSettle();
    expect(find.text('one title 1'), findsNothing);
    expect(find.text('two title 2'), findsOneWidget);
  });

  testWidgets('a search with no matches says so', (tester) async {
    await open(tester, {'solo': FakeSource('solo')});
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No results for “zzz”'), findsOneWidget);
  });
}
