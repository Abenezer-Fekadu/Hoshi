import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/features/extensions/extensions_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _index = 'https://repo.test/index.json';
const _script = 'registerSource({})';

Map<String, Object?> _manifest(int version, {List<String>? languages}) => {
  'id': 'moon',
  'name': 'Moon',
  'version': version,
  'apiVersion': 1,
  'language': 'all',
  'languages': ?languages,
  'types': ['anime'],
  'hosts': ['moon.test'],
  'changes': {'2': 'Search works again.', '3': 'Faster pages.'},
};

void main() {
  late AppDatabase database;

  Future<void> open(WidgetTester tester, {int? installed}) async {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database
        .into(database.repositories)
        .insert(RepositoriesCompanion.insert(url: _index, name: 'Repo'));
    if (installed != null) {
      await database
          .into(database.extensions)
          .insert(
            ExtensionsCompanion.insert(
              id: 'moon',
              manifest: jsonEncode(_manifest(installed)),
              script: _script,
              repositoryUrl: _index,
            ),
          );
    }
    tester.view
      ..physicalSize = const Size(420, 1300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          httpClientProvider.overrideWithValue(
            MockClient(
              (_) async => http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'name': 'Repo',
                    'extensions': [
                      {
                        'manifest': _manifest(3, languages: ['en', 'fr']),
                        'script': 'moon.js',
                        'sha256': '${sha256.convert(utf8.encode(_script))}',
                      },
                    ],
                  }),
                ),
                200,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          home: const Scaffold(body: ExtensionsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Lets drift end its streams before the test does.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('an update says what changed and can be turned down', (
    tester,
  ) async {
    await open(tester, installed: 1);
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(find.text('From version 1 to 3'), findsOneWidget);
    expect(find.text('Search works again.'), findsOneWidget);
    expect(find.text('Faster pages.'), findsOneWidget);

    await tester.tap(find.text('Keep version 1'));
    await tester.pumpAndSettle();
    expect(find.text('Update'), findsNothing);
    final row = await database.select(database.extensions).getSingle();
    expect(jsonDecode(row.manifest), containsPair('version', 1));
    await close(tester);
  });

  testWidgets('installing asks for the language', (tester) async {
    await open(tester);
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(find.text('Install Moon?'), findsOneWidget);
    await tester.tap(find.text('Language to use'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Français').last);
    await tester.pumpAndSettle();
    expect(find.text('Install Moon?'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Français'), findsOneWidget);
    await close(tester);
  });
}
