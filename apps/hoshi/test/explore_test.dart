import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/catalogue_providers.dart';
import 'package:hoshi/features/discover/explore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

/// Has titles that are popular, and is down for what is new.
class _Source implements MediaSource {
  @override
  Future<MediaPage> browse(
    SourceListing listing,
    MediaType type,
    int page,
  ) async => listing == SourceListing.latest
      ? throw const SourceException('Site is down')
      : MediaPage(
          entries: [MediaEntry(id: '1', type: type, title: 'The owl')],
          hasNextPage: false,
        );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Has nothing.
class _Catalogue implements Catalogue {
  @override
  Future<Map<Shelf, List<CatalogMedia>>> shelves(MediaType type) async => {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

InstalledExtension _extension(String id) => InstalledExtension(
  Extension(
    id: id,
    manifest:
        '{"id":"$id","name":"Site $id","version":1,"apiVersion":1,'
        '"language":"en","types":["manga"],"hosts":[]}',
    script: '',
    repositoryUrl: '',
    settings: '{}',
    enabled: true,
  ),
);

void main() {
  testWidgets('shows what the first extension that is not hidden has', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          initialPreferencesProvider.overrideWithValue(
            const AppPreferences().having(Settings.hiddenExtensions, 'a'),
          ),
          catalogueProvider.overrideWithValue(_Catalogue()),
          installedExtensionsProvider.overrideWith(
            (ref) => Stream.value([
              for (final id in 'abc'.split('')) _extension(id),
            ]),
          ),
          sourceProvider.overrideWith((ref, id) async => _Source()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) => CustomScrollView(
                slivers: exploreSlivers(ref, MediaType.manga, front: true),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Popular at Site b'), findsOneWidget);
    expect(find.text('The owl'), findsOneWidget);
    // One that is down takes no room.
    expect(find.textContaining('Latest at'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
