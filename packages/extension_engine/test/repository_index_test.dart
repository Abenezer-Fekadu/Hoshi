import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one extension that cannot be read does not hide the others', () {
    Map<String, Object?> listing(String id, {String type = 'text'}) => {
      'manifest': {
        'id': id,
        'name': id,
        'version': 1,
        'apiVersion': 1,
        'language': 'en',
        'types': ['manga'],
        'hosts': <String>[],
        'settings': [
          {'key': 'a', 'type': type, 'title': 'A', 'secret': true},
        ],
      },
      'script': 'built/$id.js',
      'sha256': 'AB',
    };
    final index = RepositoryIndex.fromJson(
      Uri.parse('https://a.test/index.json'),
      {
        'name': 'Test',
        'extensions': [
          listing('newer', type: 'unheard-of'),
          listing('fine'),
          'nonsense',
        ],
      },
    );
    final fine = index.extensions.single;
    expect(fine.manifest.id, 'fine');
    expect(fine.manifest.settings.single.isSecret, isTrue);
  });
}
