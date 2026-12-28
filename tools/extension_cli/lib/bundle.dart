import 'dart:convert';
import 'dart:io';

import 'package:json_schema/json_schema.dart';
import 'package:path/path.dart' as p;
import 'package:source_api/source_api.dart';

class ExtensionProblem implements Exception {
  const ExtensionProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// An extension as the app gets it: its manifest and one script.
typedef Bundle = ({SourceManifest manifest, String script});

/// Puts extensions together from what is in the `extensions` folder.
class Bundler {
  Bundler(this.root);

  final Directory root;

  late final _site = _schema('site');
  late final _manifest = _schema('manifest');
  late final _library = _read('lib/site.js');

  File file(String path) => File(p.join(root.path, path));

  String _read(String path) => file(path).readAsStringSync();

  JsonSchema _schema(String name) =>
      JsonSchema.create(_read('schema/$name.schema.json'));

  List<String> get ids => [
    for (final entry in Directory(p.join(root.path, 'sources')).listSync())
      if (entry is Directory) p.basename(entry.path),
  ]..sort();

  Bundle bundle(String id) {
    final folder = 'sources/$id';
    final json = _json('$folder/manifest.json', _manifest);
    final picture = file('$folder/icon.png');
    if (picture.existsSync()) {
      final bytes = picture.readAsBytesSync();
      if (bytes.length > 30000) {
        throw ExtensionProblem('$folder/icon.png is larger than 30 kB');
      }
      json['image'] = 'data:image/png;base64,${base64Encode(bytes)}';
    }
    final SourceManifest manifest;
    try {
      manifest = SourceManifest.fromJson(json);
    } on FormatException catch (error) {
      throw ExtensionProblem('$folder/manifest.json: ${error.message}');
    }
    if (manifest.id != id) {
      throw ExtensionProblem('$folder: "id" must match the folder name');
    }

    final hasSite = file('$folder/site.json').existsSync();
    final hasScript = file('$folder/main.js').existsSync();
    if (!hasSite && !hasScript) {
      throw ExtensionProblem('$folder needs a site.json, a main.js or both');
    }
    final script = StringBuffer();
    if (hasSite) {
      final config = jsonEncode(_config('$folder/site.json', manifest));
      script
        ..writeln(_library)
        ..writeln('const site = defineSite($config);');
    }
    script.write(
      hasScript ? _read('$folder/main.js') : 'registerSource(site);\n',
    );
    return (manifest: manifest, script: '$script');
  }

  Map<String, Object?> _config(String path, SourceManifest manifest) {
    var config = _json(path, null);
    if (config.remove('template') case final String template) {
      final shared = 'templates/$template.json';
      if (!file(shared).existsSync()) {
        throw ExtensionProblem('$path: there is no $shared');
      }
      config = merge(_json(shared, null), config);
    }
    config.remove(r'$schema');
    _validate(path, config, _site);
    for (final (type, part) in [
      (MediaType.manga, 'pages'),
      (MediaType.anime, 'streams'),
    ]) {
      final script = file('${p.dirname(path)}/main.js');
      if (manifest.types.contains(type) &&
          !config.containsKey(part) &&
          !script.existsSync()) {
        throw ExtensionProblem('$path: "$part" is needed for ${type.name}');
      }
    }
    return config;
  }

  Map<String, Object?> _json(String path, JsonSchema? schema) {
    final Object? json;
    try {
      json = jsonDecode(_read(path));
    } on FileSystemException {
      throw ExtensionProblem('$path is missing');
    } on FormatException catch (error) {
      throw ExtensionProblem('$path is not valid JSON: ${error.message}');
    }
    if (json is! Map<String, Object?>) {
      throw ExtensionProblem('$path must hold an object');
    }
    if (schema != null) _validate(path, json, schema);
    return json;
  }

  void _validate(String path, Object? json, JsonSchema schema) {
    final result = schema.validate(json);
    if (result.isValid) return;
    throw ExtensionProblem(
      [
        '$path:',
        for (final error in result.errors)
          '  ${error.instancePath.isEmpty ? '' : '${error.instancePath}: '}'
              '${error.message}',
      ].join('\n'),
    );
  }
}

/// [over] on top of [base], object by object. Null takes something out.
Map<String, Object?> merge(
  Map<String, Object?> base,
  Map<String, Object?> over,
) {
  final merged = {...base};
  for (final MapEntry(:key, :value) in over.entries) {
    if (value == null) {
      merged.remove(key);
    } else if ((merged[key], value) case (
      final Map<String, Object?> old,
      final Map<String, Object?> change,
    )) {
      merged[key] = merge(old, change);
    } else {
      merged[key] = value;
    }
  }
  return merged;
}
