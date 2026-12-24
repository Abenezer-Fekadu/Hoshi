import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:extension_cli/bundle.dart';

/// Checks everything in `extensions/sources`, and writes `extensions/built` and
/// `extensions/index.json`: what the app downloads.
///
/// Usage: dart run extension_cli:build_index [--check | --bump "What changed"]
///
/// `--check` writes nothing, and fails if those files are out of date.
///
/// People are only offered an update when the version is higher. So an
/// extension that changed since the last commit needs a higher one, also when
/// the change is in a template or the shared site reader. `--bump` raises the
/// version of every extension that needs it, and notes what changed.
void main(List<String> args) {
  final root = Directory('extensions');
  if (!root.existsSync()) _fail('Run this from the hoshi folder.');
  final note = switch (args) {
    ['--bump', final note] when note.trim().isNotEmpty => note.trim(),
    ['--bump', ...] => _fail('Say what changed: --bump "Fixed the search"'),
    _ => null,
  };
  final check = args.contains('--check');
  final bundler = Bundler(root);
  final published = _published();

  final files = <String, String>{};
  final entries = <Map<String, Object?>>[];
  for (final id in bundler.ids) {
    try {
      var (:manifest, :script) = bundler.bundle(id);
      final hash = '${sha256.convert(utf8.encode(script))}';
      final before = published[id];
      if (before != null &&
          before.hash != hash &&
          before.version >= manifest.version) {
        if (note == null) {
          _fail(
            '$id changed, but its version is still ${manifest.version}, so '
            'nobody would be offered the update.\n'
            'Raise it with: '
            'dart run extension_cli:build_index --bump "What changed"',
          );
        }
        _raise(bundler.file('sources/$id/manifest.json'), before.version, note);
        manifest = bundler.bundle(id).manifest;
        stdout.writeln('$id is now version ${manifest.version}.');
      }
      files['built/$id.js'] = script;
      entries.add({
        'manifest': {...manifest.raw}..remove(r'$schema'),
        'script': 'built/$id.js',
        'sha256': hash,
      });
    } on ExtensionProblem catch (problem) {
      _fail('$problem');
    }
  }

  final repository =
      jsonDecode(bundler.file('repository.json').readAsStringSync())
          as Map<String, Object?>;
  files['index.json'] =
      '${const JsonEncoder.withIndent('  ').convert({...repository, 'extensions': entries})}\n';

  for (final MapEntry(key: path, value: content) in files.entries) {
    final file = bundler.file(path);
    if (!check) {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    } else if (!file.existsSync() || file.readAsStringSync() != content) {
      _fail('extensions/$path is out of date. Run build_index.');
    }
  }
  stdout.writeln(
    '${check ? 'index.json is up to date' : 'Wrote index.json'} '
    '(${entries.length} extensions).',
  );
}

/// What people can install now, going by the last commit.
Map<String, ({int version, String hash})> _published() {
  final ProcessResult result;
  try {
    result = Process.runSync('git', [
      'show',
      'HEAD:extensions/index.json',
    ], stdoutEncoding: utf8);
  } on ProcessException {
    return const {}; // No Git, so nothing to compare with.
  }
  if (result.exitCode != 0) return const {};
  final json = jsonDecode(result.stdout as String) as Map<String, Object?>;
  return {
    for (final entry in (json['extensions'] as List).cast<Map>())
      (entry['manifest'] as Map)['id'] as String: (
        version: (entry['manifest'] as Map)['version'] as int,
        hash: entry['sha256'] as String,
      ),
  };
}

/// Changes only the lines it must, so that the file keeps its layout.
void _raise(File manifest, int from, String note) {
  final version = from + 1;
  final line = '"$version": ${jsonEncode(note)}';
  var text = manifest.readAsStringSync().replaceFirstMapped(
    RegExp(r'^(  "version": )\d+', multiLine: true),
    (match) => '${match[1]}$version',
  );
  final changes = RegExp(r'^  "changes": \{\n', multiLine: true);
  text = changes.hasMatch(text)
      ? text.replaceFirst(changes, '  "changes": {\n    $line,\n')
      : text.replaceFirstMapped(
          RegExp(r'^  "version": \d+,\n', multiLine: true),
          (match) => '${match[0]}  "changes": {\n    $line\n  },\n',
        );
  manifest.writeAsStringSync(text);
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
