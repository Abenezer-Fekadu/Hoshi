import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:hoshi/core/tracking/source_match.dart';
import 'package:source_api/source_api.dart';

InstalledExtension _extension(String id) => InstalledExtension.builtIn(
  SourceManifest(
    id: id,
    name: id,
    version: 1,
    types: const {MediaType.anime},
    apiVersion: 1,
    language: 'en',
    hosts: const [],
    raw: const {},
  ),
);

void main() {
  test('leaves out those that are only for looking in directly', () async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        initialPreferencesProvider.overrideWithValue(
          const AppPreferences().having(Settings.directExtensions, 'b'),
        ),
        sourcesForProvider.overrideWith(
          (_, _) async => [
            for (final id in ['a', 'b', 'c']) _extension(id),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    final provider = titleSourcesProvider(MediaType.anime);
    container.listen(provider, (_, _) {});
    expect(
      [for (final one in await container.read(provider.future)) one.id],
      ['a', 'c'],
    );
  });

  test('asks the others in turn until one has something to open', () async {
    final asked = <String>[];
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sourcesForProvider.overrideWith(
          (_, _) async => [
            for (final id in ['a', 'down', 'without', 'empty', 'good', 'last'])
              _extension(id),
          ],
        ),
        sourceTitleProvider.overrideWith((_, key) async {
          asked.add(key.sourceId);
          return switch (key.sourceId) {
            'down' => throw const SourceException('Down'),
            'without' => null,
            final id => (sourceId: id, entryId: '/x', type: MediaType.anime),
          };
        }),
        detailsProvider.overrideWith(
          (_, key) async => MediaDetails(
            entry: const MediaEntry(
              id: '/x',
              type: MediaType.anime,
              title: 'X',
            ),
            units: [
              if (key.sourceId != 'empty')
                const MediaUnit(id: '1', title: '1', number: 1),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    const media = (type: MediaType.anime, id: 1);
    final provider = otherSourceProvider((media: media, sourceId: 'a'));
    container.listen(provider, (_, _) {});
    expect((await container.read(provider.future))?.id, 'good');
    expect(asked, ['down', 'without', 'empty', 'good']);
  });
}
