import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:source_api/source_api.dart';

/// Reads every `extensions/<id>/manifest.json` and writes `index.json`.
///
/// Usage: dart run extension_cli:build_index [--check]
/// With `--check`, nothing is written: it fails if the index is out of date.
void main(List<String> args) {
  final root = Directory('extensions');
  if (!root.existsSync()) _fail('Run this from the hoshi folder.');

  final entries = <Map<String, Object?>>[];
  final folders = root.listSync().whereType<Directory>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final folder in folders) {
    final id = p.basename(folder.path);
    final manifestFile = File(p.join(folder.path, 'manifest.json'));
    final script = File(p.join(folder.path, 'main.js'));
    if (!manifestFile.existsSync() || !script.existsSync()) {
      _fail('$id needs both manifest.json and main.js');
    }
    try {
      final manifest = SourceManifest.fromJson(
        jsonDecode(manifestFile.readAsStringSync()),
      );
      if (manifest.id != id) _fail('$id: "id" must match the folder name');
      entries.add({
        'manifest': manifest.raw,
        'script': '$id/main.js',
        'sha256': sha256.convert(script.readAsBytesSync()).toString(),
      });
    } on FormatException catch (error) {
      _fail('$id/manifest.json: ${error.message}');
    }
  }

  final repository =
      jsonDecode(File(p.join(root.path, 'repository.json')).readAsStringSync())
          as Map<String, Object?>;
  final json = const JsonEncoder.withIndent(
    '  ',
  ).convert({...repository, 'extensions': entries});
  final index = File(p.join(root.path, 'index.json'));

  if (args.contains('--check')) {
    if (!index.existsSync() || index.readAsStringSync() != '$json\n') {
      _fail('extensions/index.json is out of date. Run build_index.');
    }
    stdout.writeln(
      'index.json is up to date (${entries.length} extension(s)).',
    );
    return;
  }
  index.writeAsStringSync('$json\n');
  stdout.writeln('Wrote index.json with ${entries.length} extension(s).');
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
