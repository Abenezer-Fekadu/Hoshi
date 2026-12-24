import 'dart:convert';
import 'dart:io';

/// Starts a new extension.
///
/// Usage: dart run extension_cli:create `<id>` `<address>` [anime] [manga]
void main(List<String> args) {
  if (args.length < 2) {
    _fail(
      'Usage: dart run extension_cli:create <id> <address> [anime] [manga]',
    );
  }
  final [id, address, ...types] = args;
  final site = Uri.tryParse(address);
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(id)) {
    _fail('The id may only have a-z, 0-9 and _, and starts with a letter.');
  }
  if (site == null || !site.hasScheme || site.host.isEmpty) {
    _fail('The address must be complete, such as https://example.com');
  }
  if (!Directory('extensions/sources').existsSync()) {
    _fail('Run this from the hoshi folder.');
  }
  final folder = Directory('extensions/sources/$id');
  if (folder.existsSync()) _fail('${folder.path} is there already.');
  folder.createSync();

  final chosen = types.isEmpty ? ['manga'] : types;
  void write(String name, Map<String, Object?> json) => File(
    '${folder.path}/$name',
  ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');
  write('manifest.json', {
    r'$schema': '../../schema/manifest.schema.json',
    'id': id,
    'name': '${id[0].toUpperCase()}${id.substring(1)}',
    'version': 1,
    'apiVersion': 1,
    'language': 'en',
    'types': chosen,
    'description': '',
    'hosts': [site.host],
    'minRequestIntervalMs': 500,
  });
  write('site.json', {
    r'$schema': '../../schema/site.schema.json',
    'baseUrl': site.origin,
    'headers': {'Referer': '{base}/'},
    'browse': {
      'url': {
        'popular': '/{type}/popular?page={page}',
        'latest': '/{type}/latest?page={page}',
      },
      'items': '.card',
      'title': '.title',
      'next': 'a.next',
    },
    'search': {'url': '/search?q={query}&page={page}'},
    'details': {
      'title': 'h1',
      'cover': '.cover img@src',
      'description': '.description',
      'author': '.author',
      'status': '.status',
      'genres': '.genres a',
      'units': {'items': '.chapters li', 'date': 'time@datetime'},
    },
    if (chosen.contains('manga')) 'pages': {'items': '.reader img'},
    if (chosen.contains('anime')) 'streams': <String, Object?>{},
  });
  stdout.writeln('''
Made ${folder.path}. Now:
  1. Fill in site.json. See docs/writing-extensions.md.
  2. tools/try_extension.sh $id''');
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
