import 'dart:convert';
import 'dart:io';

/// What the extension "My server" reads, next to the files themselves.
const catalogName = 'catalog.json';

const _pictures = {'jpg', 'jpeg', 'png', 'webp', 'gif'};
const _videos = {'mp4', 'm4v', 'mkv', 'webm'};
const _subtitles = {'srt', 'vtt'};

/// Known, but not something that can be read from a server page by page.
const _unusable = {
  'cbz': 'Unpack it into a folder of pictures',
  'cbr': 'Unpack it into a folder of pictures',
  'zip': 'Unpack it into a folder of pictures',
  'rar': 'Unpack it into a folder of pictures',
  'pdf': 'Turn it into a folder of pictures',
  'avi': 'Convert it to MP4',
  'wmv': 'Convert it to MP4',
  'mov': 'Convert it to MP4',
  'heic': 'Convert it to JPEG',
};

const _statuses = {'ongoing', 'completed', 'hiatus'};

/// The titles found, and what the person should know about the rest.
typedef Catalog = ({List<Map<String, Object?>> titles, List<String> problems});

/// Describes every title below [root]. Each folder in it is one: with videos it
/// is an anime, and with folders of pictures a manga.
///
/// Episodes and chapters that are new get [now] as their date. The others keep
/// the one from the catalog that is there already.
Catalog buildCatalog(Directory root, {DateTime? now}) {
  final problems = <String>[];
  final today = (now ?? DateTime.now()).toUtc().toIso8601String();
  final known = _knownDates(root, problems);
  final titles = <Map<String, Object?>>[];
  for (final entity in _inside(root)) {
    final name = _name(entity);
    if (entity is File) {
      if (_videos.contains(_ending(name))) {
        problems.add('$name: Put it into a folder with the name of the title');
      }
      continue;
    }
    final title = _Title(root, entity as Directory, problems);
    final found = title.describe((type, id) => known['$type $id'] ?? today);
    if (found.isEmpty) problems.add('$name: No pictures or videos in it');
    titles.addAll(found);
  }
  return (titles: titles, problems: problems);
}

/// Writes the catalog of [root]. Never leaves half a file behind.
Catalog writeCatalog(Directory root) {
  final catalog = buildCatalog(root);
  final file = File('${root.path}/$catalogName');
  File('${file.path}.new')
    ..writeAsStringSync(jsonEncode(catalog.titles), flush: true)
    ..renameSync(file.path);
  return catalog;
}

Map<String, String> _knownDates(Directory root, List<String> problems) {
  final file = File('${root.path}/$catalogName');
  if (!file.existsSync()) return const {};
  try {
    return {
      for (final title in jsonDecode(file.readAsStringSync()) as List)
        for (final unit in title['units'] as List)
          if (unit['added'] case final String added)
            '${title['type']} ${unit['id']}': added,
    };
  } on Object {
    problems.add(
      '$catalogName: The old one cannot be read, so everything counts as new',
    );
    return const {};
  }
}

class _Title {
  _Title(this.root, this.folder, this.problems) {
    _collect(folder);
  }

  final Directory root;
  final Directory folder;
  final List<String> problems;

  final videos = <File>[];
  final subtitles = <File>[];
  final pictures = <String, List<File>>{};
  File? cover;

  void _collect(Directory from) {
    for (final entity in _inside(from)) {
      if (entity is Directory) {
        _collect(entity);
      } else if (entity is File) {
        final name = _name(entity), ending = _ending(name);
        if (_unusable[ending] case final advice?) {
          problems.add('${_path(entity)}: $advice');
        } else if (_videos.contains(ending)) {
          videos.add(entity);
        } else if (_subtitles.contains(ending)) {
          subtitles.add(entity);
        } else if (_pictures.contains(ending)) {
          final stem = _stem(name).toLowerCase();
          if (from.path == folder.path &&
              const {'cover', 'poster', 'folder'}.contains(stem)) {
            cover = entity;
          } else {
            pictures.putIfAbsent(from.path, () => []).add(entity);
          }
        }
      }
    }
  }

  List<Map<String, Object?>> describe(
    String Function(String type, String id) dateOf,
  ) {
    final about = _about();
    // Pictures next to chapters or videos are extras. On their own they are
    // the only chapter.
    final loose = pictures.remove(folder.path);
    if (pictures.isEmpty && videos.isEmpty && loose != null) {
      pictures[folder.path] = loose;
    }
    // Next to videos, only what is called a chapter is one.
    if (videos.isNotEmpty) {
      pictures.removeWhere(
        (path, _) => !_chapter.hasMatch(_name(Directory(path))),
      );
    }

    Map<String, Object?> title(
      String type,
      File? picture,
      List<Map<String, Object?>> units,
    ) => {
      'id': _path(folder),
      'type': type,
      'title': _name(folder),
      ...about,
      if (picture != null) 'cover': _address(picture),
      'units': [
        for (final unit in _numbered(units))
          {...unit, 'added': dateOf(type, unit['id']! as String)},
      ],
    };

    return [
      if (videos.isNotEmpty)
        title('anime', cover, [
          for (final video in videos)
            {
              ..._named(
                _path(video),
                _name(folder),
                _stem(_name(video)),
                'Episode',
              ),
              'video': _address(video),
              if (_subtitlesOf(video) case final own when own.isNotEmpty)
                'subtitles': own,
            },
        ]),
      if (pictures.isNotEmpty)
        title('manga', cover ?? pictures.values.first.first, [
          for (final MapEntry(key: path, value: pages) in pictures.entries)
            {
              ..._named(
                _path(Directory(path)),
                _name(folder),
                path == folder.path ? 'Chapter 1' : _name(Directory(path)),
                'Chapter',
              ),
              'pages': [for (final page in pages) _address(page)],
            },
        ]),
    ];
  }

  /// What the person wrote about the title in its `title.json`.
  Map<String, Object?> _about() {
    final file = File('${folder.path}/title.json');
    if (!file.existsSync()) return const {};
    void wrong(String what) => problems.add('${_path(file)}: $what');
    final Object? about;
    try {
      about = jsonDecode(file.readAsStringSync());
    } on FormatException catch (error) {
      wrong('Not valid JSON. ${error.message}');
      return const {};
    }
    if (about is! Map<String, Object?>) {
      wrong('Has to be {"title": "…"}');
      return const {};
    }
    final result = <String, Object?>{};
    for (final MapEntry(:key, :value) in about.entries) {
      final fits = switch (key) {
        'title' ||
        'description' ||
        'author' => value is String && value.trim().isNotEmpty,
        'genres' => value is List && value.every((genre) => genre is String),
        'status' => _statuses.contains(value),
        _ => false,
      };
      if (fits) {
        result[key] = value;
      } else {
        wrong(switch (key) {
          'title' || 'description' || 'author' => '"$key" has to be a text',
          'genres' => '"genres" has to be a list of texts',
          'status' => '"status" is one of ${_statuses.join(', ')}',
          _ => '"$key" is not known',
        });
      }
    }
    return result;
  }

  /// "Episode 1.srt" and "Episode 1.en.srt" belong to "Episode 1.mp4".
  List<Map<String, Object?>> _subtitlesOf(File video) {
    final stem = _stem(video.path);
    return [
      for (final file in subtitles)
        if (_stem(file.path) case final own
            when own == stem || own.startsWith('$stem.'))
          {
            'url': _address(file),
            'label': own == stem ? 'Subtitles' : own.substring(stem.length + 1),
            if (RegExp(
                  r'^\.([a-z]{2,3}(?:-[a-z]{2,4})?)$',
                  caseSensitive: false,
                ).firstMatch(own.substring(stem.length))?[1]
                case final language?)
              'language': language.toLowerCase(),
          },
    ];
  }

  String _path(FileSystemEntity entity) => _below(root, entity).join('/');

  /// Names can hold signs that mean something in an address, such as "#".
  String _address(File file) =>
      _below(root, file).map(Uri.encodeComponent).join('/');
}

final _brackets = RegExp(r'\[[^\]]*\]|\([^)]*\)|\{[^}]*\}');
final _technical = RegExp(
  r'\b(?:\d{3,4}p|[xh]\.?26[45]|10bit|hevc|aac|flac)\b',
  caseSensitive: false,
);
final _season = RegExp(
  r'(?<![a-z])s\d+[ ._-]*e(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _volume = RegExp(
  r'(?<![a-z])(?:v|vol|volume)[ ._-]*(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _chapter = RegExp(
  r'(?<![a-z])(?:c|ch|chap|chapter|ep|e|episode|#)[ ._-]*(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _anyNumber = RegExp(r'(?<![\d.])\d+(?:\.\d+)?');

String _plain(String text) => text
    .replaceAll(_brackets, ' ')
    .replaceAll(_technical, ' ')
    .replaceAll('_', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// The name and number of the episode or chapter called [text].
///
/// The name of the [title] in it is left out, because its numbers mean
/// something else, as in "Area 88".
Map<String, Object?> _named(String id, String title, String text, String word) {
  var plain = _plain(text);
  final name = _plain(title);
  if (name.isNotEmpty && plain.toLowerCase().startsWith(name.toLowerCase())) {
    final rest = plain.substring(name.length);
    // "Naruto" is not the beginning of "Narutopia".
    if (rest.isEmpty ||
        RegExp(r'^[^\p{L}\p{N}]', unicode: true).hasMatch(rest)) {
      plain = rest.replaceFirst(RegExp(r'^[\s\-–:,.]+'), '');
    }
  }
  num? find(RegExp pattern) =>
      num.tryParse(pattern.firstMatch(plain)?[1] ?? '');
  final volume = find(_volume);
  final number =
      find(_season) ??
      find(_chapter) ??
      (volume == null
          ? num.tryParse(_anyNumber.allMatches(plain).lastOrNull?[0] ?? '')
          : null);
  final bare = RegExp(r'^\d+(?:\.\d+)?$').hasMatch(plain);
  return {
    'id': id,
    'title': bare
        ? '$word $number'
        : plain.isEmpty
        ? text
        : plain,
    'number': ?number,
    'volume': ?volume,
  };
}

/// Puts them in order. Numbers that come twice say nothing, as with several
/// seasons in one title. Then the folder tells them apart.
List<Map<String, Object?>> _numbered(List<Map<String, Object?>> units) {
  final numbers = {for (final unit in units) unit['number'] as num?};
  if (numbers.length == units.length && !numbers.contains(null)) {
    return units
      ..sort((a, b) => (a['number']! as num).compareTo(b['number']! as num));
  }
  if (numbers.length == units.length) {
    // A film is all there is of it, which lists count as one.
    if (units case [final only] when only['video'] != null) only['number'] = 1;
    return units;
  }
  return [
    for (final unit in units)
      {
        ...unit,
        if ((unit['id']! as String).split('/') case [_, ..., final parent, _])
          'title': '$parent, ${unit['title']}',
      }..remove('number'),
  ];
}

/// What is in [folder], in the order people expect, without what computers
/// leave behind.
List<FileSystemEntity> _inside(Directory folder) =>
    folder
        .listSync()
        .where((entity) => !RegExp(r'^(?:[.@]|__)').hasMatch(_name(entity)))
        .toList()
      ..sort((a, b) => compareNatural(_name(a), _name(b)));

List<String> _below(Directory root, FileSystemEntity entity) => entity
    .uri
    .pathSegments
    .where((part) => part.isNotEmpty)
    .skip(root.uri.pathSegments.where((part) => part.isNotEmpty).length)
    .toList();

String _name(FileSystemEntity entity) =>
    entity.uri.pathSegments.lastWhere((part) => part.isNotEmpty);

String _ending(String name) =>
    name.contains('.') ? name.split('.').last.toLowerCase() : '';

String _stem(String name) => name.substring(0, name.lastIndexOf('.'));

/// Like people sort: "Chapter 9" comes before "Chapter 10".
int compareNatural(String a, String b) {
  final parts = RegExp(r'\d+|\D+');
  final x = [for (final m in parts.allMatches(a.toLowerCase())) m[0]!];
  final y = [for (final m in parts.allMatches(b.toLowerCase())) m[0]!];
  for (var i = 0; i < x.length && i < y.length; i++) {
    final order = switch ((BigInt.tryParse(x[i]), BigInt.tryParse(y[i]))) {
      (final m?, final n?) => m.compareTo(n),
      _ => x[i].compareTo(y[i]),
    };
    if (order != 0) return order;
  }
  final order = x.length.compareTo(y.length);
  return order != 0 ? order : a.compareTo(b);
}
