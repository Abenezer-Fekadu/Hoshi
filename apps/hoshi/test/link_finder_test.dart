import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/sources/extension_service.dart';
import 'package:hoshi/core/sources/link_finder.dart';
import 'package:hoshi/core/sources/source_providers.dart';
import 'package:source_api/source_api.dart';

class _Source implements MediaSource {
  _Source(this.name, this.asked);

  final String name;
  final List<String> asked;

  @override
  Future<TitleAddress?> locate(Uri link) async {
    asked.add(name);
    if (name == 'broken') throw const SourceException('No');
    return link.path == '/m/1' ? (id: '/m/1', type: MediaType.manga) : null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

InstalledExtension _extension(String id, String host, {bool enabled = true}) =>
    InstalledExtension(
      Extension(
        id: id,
        manifest:
            '{"id":"$id","name":"$id","version":1,"apiVersion":1,'
            '"language":"en","types":["manga"],"hosts":["$host"]}',
        script: '',
        repositoryUrl: '',
        settings: '{}',
        enabled: enabled,
      ),
    );

void main() {
  test('only extensions of that site are asked about a link', () async {
    final asked = <String>[];
    final container = ProviderContainer(
      overrides: [
        installedExtensionsProvider.overrideWith(
          (ref) => Stream.value([
            _extension('other', 'other.test'),
            _extension('off', 'site.test', enabled: false),
            _extension('broken', 'site.test'),
            _extension('site', 'site.test'),
          ]),
        ),
        sourceProvider.overrideWith((ref, id) async => _Source(id, asked)),
      ],
    );
    addTearDown(container.dispose);
    final finder = container.read(linkFinderProvider);
    expect(await finder.find(Uri.parse('https://site.test/m/1')), (
      sourceId: 'site',
      entryId: '/m/1',
      type: MediaType.manga,
    ));
    expect(asked, ['broken', 'site']);
    expect(await finder.find(Uri.parse('https://site.test/about')), isNull);
    expect(await finder.find(Uri.parse('https://nobody.test/m/1')), isNull);
  });
}
