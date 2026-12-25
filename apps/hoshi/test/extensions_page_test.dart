import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/features/extensions/extension_providers.dart';
import 'package:hoshi/features/extensions/extensions_page.dart';
import 'package:material_ui/material_ui.dart';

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
    expect(find.text('My files'), findsOneWidget);
  });
}
