import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/features/extensions/extension_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

SourceManifest _manifest(Map<String, Object?> more) => SourceManifest.fromJson({
  'id': 'one',
  'name': 'One',
  'version': 1,
  'apiVersion': 1,
  'language': 'en',
  'types': ['manga'],
  'hosts': <String>[],
  ...more,
});

void main() {
  test('every extension here has a picture', () {
    final index = jsonDecode(
      File('../../extensions/index.json').readAsStringSync(),
    ) as Map;
    for (final entry in index['extensions'] as List) {
      final manifest = SourceManifest.fromJson((entry as Map)['manifest']);
      expect(manifest.image, isNotNull, reason: manifest.id);
    }
  });

  test('takes only small pictures from inside the manifest', () {
    for (final image in [
      'https://example.com/a.png',
      'data:text/html;base64,AAAA',
      'data:image/png;base64,***',
      'data:image/png;base64,${'A' * 200000}',
      3,
    ]) {
      expect(_manifest({'image': image}).image, isNull);
    }
    expect(_manifest({'image': 'data:image/png;base64,AAAA'}).image, [0, 0, 0]);
  });

  test('looks for a missing picture next to the index', () {
    SourceManifest from(String repository, [String? image]) =>
        SourceManifest.fromJson({
          ..._manifest({'image': ?image}).raw,
        }, repository: Uri.parse(repository));
    expect(
      from('https://a.test/main/extensions/index.json').imageUrl,
      Uri.parse('https://a.test/main/extensions/sources/one/icon.png'),
    );
    expect(
      from('https://a.test/index.json', 'data:image/png;base64,AAAA').imageUrl,
      isNull,
    );
    expect(_manifest({}).imageUrl, isNull);
  });

  testWidgets('shows a letter without a picture, and what it is for', (
    tester,
  ) async {
    Future<void> show(SourceManifest manifest) => tester.pumpWidget(
      MaterialApp(home: Center(child: ExtensionBadge(manifest))),
    );
    await show(_manifest({}));
    expect(find.text('O'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_rounded), findsNothing);

    await show(
      _manifest({
        'types': ['anime', 'manga'],
      }),
    );
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_rounded), findsOneWidget);
  });
}
