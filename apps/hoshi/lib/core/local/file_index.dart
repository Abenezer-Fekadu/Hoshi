import 'dart:math' as math;

import 'package:source_api/source_api.dart' show MediaType;

import 'episode_index.dart';

/// A file below a folder that the person chose.
class FoundFile {
  const FoundFile(this.path, this.ref, {this.size = 0, this.modified = 0});

  factory FoundFile.fromJson(List<Object?> json) => FoundFile(
    json[0]! as String,
    json[1]! as String,
    size: json[2]! as int,
    modified: json[3]! as int,
  );

  /// Below the chosen folder, with "/" between the parts.
  final String path;

  /// How to open it: a path, or an address of Android's file system.
  final String ref;
  final int size;

  /// In milliseconds.
  final int modified;

  List<Object?> toJson() => [path, ref, size, modified];
}

/// A chapter or volume: one archive, or the pictures in one folder. Or an
/// episode: a video, with subtitles after it.
class LocalUnit {
  const LocalUnit({
    required this.id,
    required this.title,
    required this.files,
    this.number,
    this.volume,
  });

  factory LocalUnit.fromJson(Map<String, Object?> json) => LocalUnit(
    id: json['id']! as String,
    title: json['title']! as String,
    number: (json['number'] as num?)?.toDouble(),
    volume: (json['volume'] as num?)?.toDouble(),
    files: [
      for (final file in json['files']! as List)
        FoundFile.fromJson(file as List),
    ],
  );

  /// Its path below the chosen folder, so that it stays the same when the
  /// folder is moved or is found on another device.
  final String id;
  final String title;

  /// The chapter. Null for a volume, which is many of them.
  final double? number;
  final double? volume;
  final List<FoundFile> files;

  bool get isArchive => files.length == 1 && isArchiveName(files.single.path);

  DateTime get modified => DateTime.fromMillisecondsSinceEpoch(
    files.map((file) => file.modified).fold(0, math.max),
  );

  /// Differs when the content does.
  String get version =>
      '$id ${files.fold(0, (sum, file) => sum + file.size)} '
      '${files.length} ${modified.millisecondsSinceEpoch}';

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'number': number,
    'volume': volume,
    'files': [for (final file in files) file.toJson()],
  };
}

/// A manga or an anime: a folder, or loose files that belong together by name.
class LocalTitle {
  const LocalTitle(
    this.name,
    this.units, {
    this.type = MediaType.manga,
    this.cover,
  });

  factory LocalTitle.fromJson(Map<String, Object?> json) => LocalTitle(
    json['name']! as String,
    [
      for (final unit in json['units']! as List)
        LocalUnit.fromJson((unit as Map).cast()),
    ],
    type: json['type'] == 'anime' ? MediaType.anime : MediaType.manga,
    cover: json['cover'] == null
        ? null
        : FoundFile.fromJson(json['cover']! as List),
  );

  final String name;
  final MediaType type;

  /// What identifies it. A manga and its anime can have the same name, and no
  /// folder has a slash in its.
  String get id => type == MediaType.manga ? name : 'anime/$name';
  final List<LocalUnit> units;

  /// A picture that is named "cover". Without it, the first page is used.
  final FoundFile? cover;

  DateTime get modified =>
      units.map((unit) => unit.modified).reduce((a, b) => a.isAfter(b) ? a : b);

  LocalTitle joinedWith(LocalTitle other) {
    final known = {for (final unit in units) unit.id};
    return LocalTitle(
      name,
      [
        ...units,
        for (final unit in other.units)
          if (!known.contains(unit.id)) unit,
      ],
      type: type,
      cover: cover ?? other.cover,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'type': type.name,
    'units': [for (final unit in units) unit.toJson()],
    'cover': cover?.toJson(),
  };
}

final _archive = RegExp(
  r'\.(cbz|zip|cbr|rar|cb7|7z|cbt|tar|epub)$',
  caseSensitive: false,
);
final _picture = RegExp(
  r'\.(jpe?g|png|webp|gif|avif|bmp)$',
  caseSensitive: false,
);

bool isArchiveName(String path) => _archive.hasMatch(path);
bool isPictureName(String path) => _picture.hasMatch(path) && !isHidden(path);

/// Leaves out what systems put into folders and archives of their own accord.
bool isHidden(String path) =>
    path.split('/').any((part) => part.startsWith('.') || part == '__MACOSX');

/// Folders that only sort what is in them.
final _sorting = RegExp(
  r'^(anime|manga|manhwa|manhua|comics?|videos?|shows|movies|films)$',
  caseSensitive: false,
);

/// Makes anime and manga out of the files below a folder that is called
/// [folder]. Videos are episodes, and archives and pictures are chapters.
List<LocalTitle> indexFiles(List<FoundFile> files, String folder) {
  // By the folder that sorts them, or nothing.
  final shelves = <String, List<FoundFile>>{};
  for (final file in files) {
    if (isHidden(file.path)) continue;
    final slash = file.path.indexOf('/');
    final first = slash < 0 ? '' : file.path.substring(0, slash);
    final below = _sorting.hasMatch(first) ? '$first/' : '';
    shelves.putIfAbsent(below, () => []).add(file);
  }
  final titles = <String, LocalTitle>{};
  for (final MapEntry(key: below, value: files) in shelves.entries) {
    final name = below.isEmpty ? folder : below.substring(0, below.length - 1);
    final videos = indexVideos(files, name, below: below);
    // Next to videos, pictures are covers and the like.
    final homes = {
      for (final anime in videos)
        for (final unit in anime.units)
          if (unit.id.substring(below.length).split('/') case [
            final home,
            _,
            ...,
          ])
            '$below$home/',
    };
    final others = [
      for (final file in files)
        if (!isPictureName(file.path) || !homes.any(file.path.startsWith)) file,
    ];
    for (final title in [...videos, ..._indexManga(others, name, below)]) {
      titles.update(
        title.id,
        (other) => other.joinedWith(title),
        ifAbsent: () => title,
      );
    }
  }
  return titles.values.toList()..sort((a, b) => compareNatural(a.name, b.name));
}

/// Makes manga out of the files below a folder that is called [folder].
///
/// Each folder in it is a manga, whose archives and folders with pictures are
/// its chapters, however deep they are. Loose files in it belong together when
/// they are named alike. The folder may also be that of a single manga.
List<LocalTitle> _indexManga(
  List<FoundFile> files,
  String folder,
  String below,
) {
  final groups = <String, List<FoundFile>>{};
  for (final file in files) {
    if (!isArchiveName(file.path) && !isPictureName(file.path)) continue;
    final path = file.path.substring(below.length);
    final slash = path.indexOf('/');
    final String name;
    if (slash >= 0) {
      final first = path.substring(0, slash);
      // "Chapter 1" is not the name of a manga, but part of this one.
      name = seriesOf(first).isEmpty ? folder : first;
    } else {
      final series = isArchiveName(path) ? seriesOf(path) : '';
      name = series.isEmpty ? folder : series;
    }
    groups.putIfAbsent(name, () => []).add(file);
  }
  return [
    for (final MapEntry(key: name, value: files) in groups.entries)
      ?_manga(name, files, below),
  ];
}

LocalTitle? _manga(String name, List<FoundFile> files, String below) {
  final units = <LocalUnit>[];
  final pictures = <String, List<FoundFile>>{};
  FoundFile? cover;
  // The shortest path that all of it has in common is the manga's own folder.
  final home = files.every((file) => file.path.startsWith('$below$name/'))
      ? '$below$name'
      : below.isEmpty
      ? ''
      : below.substring(0, below.length - 1);
  for (final file in files) {
    if (isArchiveName(file.path)) {
      units.add(
        _unit(name, home, file.path.replaceFirst(_archive, ''), file.path, [
          file,
        ]),
      );
      continue;
    }
    final slash = file.path.lastIndexOf('/');
    final parent = slash < 0 ? '' : file.path.substring(0, slash);
    final own = file.path.substring(slash + 1).toLowerCase();
    if (parent == home && RegExp(r'^(cover|folder|poster)\.').hasMatch(own)) {
      cover = file;
    } else {
      pictures.putIfAbsent(parent, () => []).add(file);
    }
  }
  // Pictures next to chapters are extras. On their own they are the chapter.
  final loose = pictures.remove(home);
  for (final MapEntry(key: path, value: files) in pictures.entries) {
    units.add(_unit(name, home, path, path, files));
  }
  if (units.isEmpty && loose != null) {
    units.add(
      LocalUnit(
        id: home.isEmpty ? '$name/' : home,
        title: name,
        files: _sorted(loose),
      ),
    );
  }
  if (units.isEmpty) return null;
  units.sort((a, b) => compareNatural(a.id, b.id));
  // Files may be named in several ways, but not if chapters start over in
  // every volume.
  final numbers = {for (final unit in units) unit.number};
  if (!numbers.contains(null) && numbers.length == units.length) {
    units.sort((a, b) => a.number!.compareTo(b.number!));
  }
  return LocalTitle(name, units, cover: cover);
}

LocalUnit _unit(
  String manga,
  String home,
  String path,
  String id,
  List<FoundFile> files,
) {
  final below = home.isEmpty ? path : path.substring(home.length + 1);
  final parts = [for (final part in below.split('/')) _tidy(part, manga)];
  final (:chapter, :volume) = numbersOf(path.split('/').last, manga);
  return LocalUnit(
    id: id,
    title: parts.where((part) => part.isNotEmpty).join(', '),
    number: chapter,
    volume: volume,
    files: _sorted(files),
  );
}

List<FoundFile> _sorted(List<FoundFile> files) =>
    files..sort((a, b) => compareNatural(a.path, b.path));

final _brackets = RegExp(r'\[[^\]]*\]|\([^)]*\)|\{[^}]*\}');
final _volume = RegExp(
  r'(?<![a-z])(?:v|vol|volume|tome|band)[ ._-]*(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _chapter = RegExp(
  r'(?<![a-z])(?:c|ch|chp|chap|chapter|ep|episode|#)[ ._-]*(\d+(?:\.\d+)?)',
  caseSensitive: false,
);
final _anyNumber = RegExp(r'(?<![\d.])\d+(?:\.\d+)?');

String _plain(String text) => text
    .replaceFirst(_archive, '')
    .replaceAll(_brackets, ' ')
    .replaceAll('_', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _without(String text, String manga) {
  final plain = _plain(text);
  final name = _plain(manga);
  if (name.isEmpty || !plain.toLowerCase().startsWith(name.toLowerCase())) {
    return plain;
  }
  final rest = plain.substring(name.length);
  // "Naruto" is not the beginning of "Narutopia".
  return rest.isEmpty || RegExp(r'^[^\p{L}\p{N}]', unicode: true).hasMatch(rest)
      ? rest.replaceFirst(RegExp(r'^[\s\-–:,.]+'), '')
      : plain;
}

/// The chapter and volume that a file or folder is about.
({double? chapter, double? volume}) numbersOf(String text, String manga) {
  final rest = _without(text, manga);
  double? find(RegExp pattern) =>
      double.tryParse(pattern.firstMatch(rest)?[1] ?? '');
  final volume = find(_volume);
  return (
    chapter:
        find(_chapter) ??
        (volume == null
            ? double.tryParse(_anyNumber.allMatches(rest).lastOrNull?[0] ?? '')
            : null),
    volume: volume,
  );
}

/// "[Group] Title c005 (2020)" as "Chapter 5".
String _tidy(String text, String manga) {
  final rest = _without(text, manga);
  if (rest.isEmpty) return _plain(text).isEmpty ? text : _plain(text);
  final bare = RegExp(r'^\d+(?:\.\d+)?$').hasMatch(rest);
  final left = rest
      .replaceFirst(_volume, '')
      .replaceFirst(_chapter, '')
      .replaceAll(RegExp(r'[\s\-–:,.]+'), '');
  if (!bare && left.isNotEmpty) return rest;
  final (:chapter, :volume) = numbersOf(text, manga);
  String show(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
  return [
    if (volume != null) 'Volume ${show(volume)}',
    if (chapter != null) 'Chapter ${show(chapter)}',
  ].join(', ');
}

/// What a file is called before its number, or empty if that is all there is:
/// "One Piece v01.cbz" belongs to "One Piece".
String seriesOf(String text) {
  final plain = _plain(text);
  final starts = [
    for (final pattern in [_volume, _chapter])
      ?pattern.firstMatch(plain)?.start,
    // A number in the middle may be part of the name, as in "20th Century".
    ?RegExp(r'(?<![\d.])\d+(?:\.\d+)?$').firstMatch(plain)?.start,
  ];
  final end = starts.isEmpty ? plain.length : starts.reduce(math.min);
  return plain
      .substring(0, end)
      .replaceFirst(RegExp(r'[\s\-–:,.]+$'), '')
      .trim();
}

/// Like people sort: "Chapter 9" comes before "Chapter 10".
int compareNatural(String a, String b) {
  final parts = RegExp(r'\d+|\D+');
  final x = parts.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = parts.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final numbers = (BigInt.tryParse(x[i]), BigInt.tryParse(y[i]));
    final order = switch (numbers) {
      (final m?, final n?) => m.compareTo(n),
      _ => x[i].compareTo(y[i]),
    };
    if (order != 0) return order;
  }
  final order = x.length.compareTo(y.length);
  return order != 0 ? order : a.compareTo(b);
}
