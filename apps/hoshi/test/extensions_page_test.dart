import 'dart:convert';

import 'package:drift/native.dart';
import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/cache/caches.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/picture_sites.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/extensions/extension_providers.dart';
import 'package:hoshi/features/extensions/extension_widgets.dart';
import 'package:hoshi/features/extensions/extensions_page.dart';
import 'package:hoshi/features/extensions/language_sheet.dart';
import 'package:hoshi/features/extensions/repository_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

void main() {
  testWidgets('own files can be reached before there is any extension', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          installedExtensionsProvider.overrideWith((ref) => Stream.value([])),
          repositoriesProvider.overrideWith((ref) => Stream.value([])),
        ],
        child: const MaterialApp(home: Scaffold(body: ExtensionsPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add a repository to begin'), findsOneWidget);
    expect(find.text('Local sources'), findsOneWidget);
  });

  testWidgets('narrows the list, and marks what is private or for adults', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(500, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    SourceManifest manifest(
      String id, {
      int version = 1,
      String language = 'en',
      String? content,
    }) => SourceManifest.fromJson({
      'id': id,
      'name': id.toUpperCase(),
      'version': version,
      'apiVersion': sourceApiVersion,
      'language': language,
      'types': ['manga'],
      'hosts': <String>[],
      'content': ?content,
    });
    InstalledExtension installed(SourceManifest manifest) => InstalledExtension(
      Extension(
        id: manifest.id,
        manifest: jsonEncode(manifest.raw),
        script: '',
        repositoryUrl: 'r',
        enabled: true,
        settings: '{}',
      ),
    );
    ExtensionListing listing(SourceManifest manifest) => ExtensionListing(
      manifest: manifest,
      scriptUrl: Uri.parse('https://example.com/a.js'),
      sha256: '',
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        extensionCacheUseProvider.overrideWith((ref, id) => CacheUse.none),
        installedExtensionsProvider.overrideWith(
          (ref) => Stream.value([
            installed(manifest('one')),
            installed(manifest('two', content: 'mixed')),
          ]),
        ),
        repositoriesProvider.overrideWith(
          (ref) => Stream.value([const Repository(url: 'r', name: 'Repo')]),
        ),
        repositoryIndexProvider.overrideWith(
          (ref, url) => RepositoryIndex(
            url: Uri.parse(url),
            name: 'Repo',
            extensions: [
              listing(manifest('one', version: 2)),
              listing(manifest('english')),
              listing(manifest('french', language: 'fr')),
              listing(manifest('grown', content: 'adult')),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(preferencesProvider.notifier)
        .set(Settings.mediaType, MediaType.manga);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ExtensionsPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Installed 2'), findsOneWidget);
    expect(find.text('Needs update 1'), findsOneWidget);
    expect(find.text('Not installed 2'), findsOneWidget);
    expect(find.text('Some 18+'), findsOneWidget);
    expect(find.text('GROWN'), findsNothing);

    await tester.tap(find.text('Needs update 1'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ExtensionTile, 'ONE'), findsOneWidget);
    expect(find.widgetWithText(ExtensionTile, 'TWO'), findsNothing);
    expect(find.text('ENGLISH'), findsNothing);

    // Two at once.
    await tester.tap(find.text('Not installed 2'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ExtensionTile, 'ONE'), findsOneWidget);
    expect(find.text('ENGLISH'), findsOneWidget);
    expect(find.text('FRENCH'), findsOneWidget);

    final preferences = container.read(preferencesProvider.notifier);
    await preferences.set(Settings.extensionLanguages, 'fr');
    await preferences.set(Settings.privateExtensions, 'one');
    await tester.pumpAndSettle();
    expect(find.text('ENGLISH'), findsNothing);
    expect(find.text('FRENCH'), findsOneWidget);
    expect(find.text('Not installed 1'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);
    expect(container.read(preferencesProvider).isPrivate('one'), isTrue);
    expect(container.read(preferencesProvider).isPrivate('two'), isFalse);

    // Pinned from its menu.
    expect(find.text('v1 → v2'), findsOneWidget);
    await tester.tap(find.byTooltip('More for ONE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin to the top'));
    await tester.pumpAndSettle();
    expect(
      container.read(preferencesProvider).get(Settings.pinnedExtensions),
      'one',
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Pinned')), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('keeps the order of the person, with new ones last', () {
    InstalledExtension extension(String id) => InstalledExtension(
      Extension(
        id: id,
        manifest: jsonEncode({
          'id': id,
          'name': id,
          'version': 1,
          'apiVersion': 1,
          'language': 'en',
          'types': ['manga'],
          'hosts': <String>[],
        }),
        script: '',
        repositoryUrl: 'r',
        enabled: true,
        settings: '{}',
      ),
    );
    final all = [
      for (final id in ['a', 'b', 'c']) extension(id),
    ];
    expect(inOrder(all, ['c', 'gone', 'a']).map((e) => e.id), ['c', 'a', 'b']);
    expect(inOrder(all, const []).map((e) => e.id), ['a', 'b', 'c']);
  });

  test('anime and manga each have an order, with the pinned first', () async {
    InstalledExtension extension(String id, List<String> types) =>
        InstalledExtension(
          Extension(
            id: id,
            manifest: jsonEncode({
              'id': id,
              'name': id,
              'version': 1,
              'apiVersion': 1,
              'language': 'en',
              'types': types,
              'hosts': <String>[],
            }),
            script: '',
            repositoryUrl: 'r',
            enabled: true,
            settings: '{}',
          ),
        );
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        installedExtensionsProvider.overrideWith(
          (ref) => Stream.value([
            extension('a', ['anime', 'manga']),
            extension('b', ['anime', 'manga']),
            extension('c', ['manga']),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    for (final type in MediaType.values) {
      container.listen(orderedExtensionsProvider(type), (_, _) {});
    }
    Future<List<String>> order(MediaType type) async => [
      for (final e in await container.read(
        orderedExtensionsProvider(type).future,
      ))
        e.id,
    ];
    final preferences = container.read(preferencesProvider.notifier);
    await preferences.set(Settings.extensionOrder(MediaType.manga), 'c,b,a');
    expect(await order(MediaType.manga), ['c', 'b', 'a']);
    expect(await order(MediaType.anime), ['a', 'b']);
    await preferences.set(Settings.pinnedExtensions, 'b');
    expect(await order(MediaType.manga), ['b', 'c', 'a']);
    expect(await order(MediaType.anime), ['b', 'a']);
  });

  test('remembers where the pictures of each came from', () {
    var text = withSites('', 'a', {'one.example', 'two.example'});
    text = withSites(text, 'ab', {'three.example'});
    expect(sitesIn(text, 'a'), {'one.example', 'two.example'});
    expect(sitesIn(text, 'ab'), {'three.example'});
    expect(sitesIn(text, 'b'), isEmpty);
    text = withSites(text, 'a', {'four.example'});
    expect(sitesIn(text, 'a'), {'four.example'});
    expect(sitesIn(text, 'ab'), {'three.example'});
  });

  test('knows the page of a repository', () {
    String page(String address) => '${repositoryPage(address)}';
    expect(
      page('https://raw.githubusercontent.com/some/thing/main/index.json'),
      'https://github.com/some/thing',
    );
    expect(
      page('https://github.com/some/thing/raw/repo/index.json'),
      'https://github.com/some/thing',
    );
    expect(
      page('https://some.github.io/thing/index.json'),
      'https://github.com/some/thing',
    );
    expect(
      page('http://localhost:8080/extensions/index.json'),
      'http://localhost:8080/extensions/index.json',
    );
  });

  testWidgets('builds only what is in view of a large repository', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final listings = [
      for (var i = 0; i < 3000; i++)
        ExtensionListing(
          manifest: SourceManifest.fromJson({
            'id': 'e$i',
            'name': 'Number $i',
            'version': 1,
            'apiVersion': sourceApiVersion,
            'language': 'en',
            'types': [i.isEven ? 'manga' : 'anime'],
            'hosts': <String>[],
          }),
          scriptUrl: Uri.parse('https://example.com/a.js'),
          sha256: '',
        ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          installedExtensionsProvider.overrideWith((ref) => Stream.value([])),
          repositoriesProvider.overrideWith(
            (ref) => Stream.value([
              const Repository(url: 'r', name: 'One'),
              const Repository(url: 'q', name: 'Two'),
            ]),
          ),
          repositoryIndexProvider.overrideWith(
            (ref, url) => RepositoryIndex(
              url: Uri.parse(url),
              name: url,
              extensions: listings,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ExtensionsPage())),
      ),
    );
    await tester.pumpAndSettle();
    // Those for manga are on the other side.
    expect(find.text('Not installed 3000'), findsOneWidget);
    expect(find.text('Number 0'), findsNothing);
    expect(
      find.byType(ExtensionTile, skipOffstage: false).evaluate().length,
      lessThan(20),
    );

    expect(find.byTooltip('Back to top'), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2500));
    await tester.pumpAndSettle();
    expect(find.text('Local sources'), findsNothing);
    await tester.tap(find.byTooltip('Back to top'));
    await tester.pumpAndSettle();
    expect(find.text('Local sources'), findsOneWidget);
    expect(find.byTooltip('Back to top'), findsNothing);

    await tester.enterText(find.byType(TextField), 'number 2999');
    await tester.pumpAndSettle();
    expect(find.text('Number 2999'), findsWidgets);
    expect(find.text('Number 0'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Nothing here fits what you are looking for.',
        skipOffstage: false,
      ),
      findsWidgets,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a long list of languages begins short', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    String? chosen;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => chosen = await pickLanguage(
                  context,
                  title: 'In',
                  languages: 'en fr de es it pt ja ko zh ru'.split(' '),
                  current: 'en',
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Show 5 more'), findsOneWidget);
    expect(find.text(languageName('ja')), findsNothing);
    await tester.enterText(find.byType(TextField), languageName('ja'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, languageName('ja')));
    await tester.pumpAndSettle();
    expect(chosen, 'ja');
    expect(fewLanguages(['en', 'fr', 'de', 'es']), contains('and 2 more'));
  });

  testWidgets('languages are saved when their sheet closes', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);
    String saved() =>
        container.read(preferencesProvider).get(Settings.extensionLanguages);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () =>
                    chooseLanguages(context, ref, {'fr': 1, 'de': 4, 'es': 3}),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(languageName('fr')));
    await tester.tap(find.text(languageName('de')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
    expect(saved(), isEmpty);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(saved(), 'fr,de');
  });
}
