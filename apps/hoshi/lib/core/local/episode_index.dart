import 'package:source_api/source_api.dart' show MediaType;

import 'file_index.dart';

final _video = RegExp(
  r'\.(mkv|mp4|m4v|webm|avi|mov|ts|m2ts|ogv|wmv|flv)$',
  caseSensitive: false,
);
final _subtitles = RegExp(r'\.(srt|vtt)$', caseSensitive: false);
final _ending = RegExp(r'\.[A-Za-z0-9]{2,4}$');

bool isVideoName(String path) => _video.hasMatch(path);
bool isSubtitlesName(String path) => _subtitles.hasMatch(path);

final _brackets = RegExp(r'\[[^\]]*\]|\([^)]*\)|\{[^}]*\}');

/// What people write about the file and not about the episode. Everything
/// after it is of the same kind.
final _technical = RegExp(
  r'\b(?:\d{3,4}[pi]|4k|x26[45]|h ?26[45]|hevc|av1|10 ?bits?|bluray|blu-ray|'
  r'bdrip|bd|web-?dl|web-?rip|webrip|hdtv|dvdrip|dvd|remux|multi|dual audio|'
  r'aac|flac|opus|uncensored)\b.*$',
  caseSensitive: false,
);
final _season = RegExp(
  r'^(?:season|series|staffel|saison|s)[ ._-]*(\d+)$',
  caseSensitive: false,
);
final _numbered = [
  RegExp(r'\bs(\d+) ?e(\d+(?:\.\d+)?)(?:v\d)?\b', caseSensitive: false),
  RegExp(
    r'\b()(?:episode|ep|e|folge|#) ?(\d+(?:\.\d+)?)(?:v\d)?\b',
    caseSensitive: false,
  ),
  RegExp(r' - ()(\d+(?:\.\d+)?)(?:v\d)?(?= |$)', caseSensitive: false),
  RegExp(r'(?:^|(?<= ))()(\d+(?:\.\d+)?)(?:v\d)?$', caseSensitive: false),
  RegExp(r'^()(\d+(?:\.\d+)?)(?:v\d)?(?= )', caseSensitive: false),
];

/// "[Group] Some.Show.S01E02.The.Lamp.1080p.WEB.mkv" as "Some Show S01E02 The
/// Lamp".
String _plain(String file) {
  var text = file.split('/').last;
  if (isVideoName(text)) text = text.replaceFirst(_ending, '');
  text = text.replaceAll(_brackets, ' ').replaceAll('_', ' ');
  // Dots stand for spaces, unless there are spaces as well.
  if (!text.trim().contains(' ')) {
    text = text.replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' ');
    text = text.replaceAllMapped(
      RegExp(r'(\d)\.(\d{3,4}p)', caseSensitive: false),
      (match) => '${match[1]} ${match[2]}',
    );
  }
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final short = text.replaceFirst(_technical, '').trim();
  return _trimmed(short.isEmpty ? text : short);
}

String _trimmed(String text) =>
    text.replaceAll(RegExp(r'^[\s\-–:,.]+|[\s\-–:,.]+$'), '');

typedef EpisodeName = ({
  String series,
  int? season,
  double? number,

  /// What it is called after its number.
  String name,
});

/// Takes the name of a video apart. [series] is known where it is the name of
/// a folder, which may have a number in it.
EpisodeName readEpisodeName(String file, {String? series}) {
  final whole = _plain(file);
  var text = whole;
  if (series != null) {
    final known = _plain(series);
    if (known.isNotEmpty &&
        text.toLowerCase().startsWith(known.toLowerCase())) {
      final rest = text.substring(known.length);
      if (rest.isEmpty ||
          RegExp(r'^[^\p{L}\p{N}]', unicode: true).hasMatch(rest)) {
        text = rest;
      }
    }
  }
  for (final pattern in _numbered) {
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    return (
      series: _trimmed(text.substring(0, match.start)),
      season: int.tryParse(match[1]!),
      number: double.parse(match[2]!),
      name: _trimmed(text.substring(match.end)),
    );
  }
  return (series: whole, season: null, number: null, name: _trimmed(text));
}

/// The season that a folder is about, as in "Season 2".
int? seasonOf(String folder) =>
    int.tryParse(_season.firstMatch(_plain(folder))?[1] ?? '');

/// Makes anime out of the videos in [files]. Each folder is one, with folders
/// for its seasons or without. Loose videos belong together when they are
/// named alike. [folder] is the name of the one that all of them are in.
///
/// [below] is what the paths begin with that is no title, such as "Anime/".
List<LocalTitle> indexVideos(
  List<FoundFile> files,
  String folder, {
  String below = '',
}) {
  final groups = <String, List<FoundFile>>{};
  for (final file in files) {
    if (!isVideoName(file.path)) continue;
    final path = file.path.substring(below.length);
    final slash = path.indexOf('/');
    final String name;
    if (slash >= 0) {
      final first = path.substring(0, slash);
      name = seasonOf(first) == null ? first : folder;
    } else {
      final series = readEpisodeName(path).series;
      name = series.isEmpty ? folder : series;
    }
    groups.putIfAbsent(name, () => []).add(file);
  }
  return [
    for (final MapEntry(key: name, value: videos) in groups.entries)
      LocalTitle(
        name,
        _episodes(name, videos, files, '$below$name/'),
        type: MediaType.anime,
        cover: files
            .where(
              (file) =>
                  file.path.startsWith('$below$name/') &&
                  isPictureName(file.path) &&
                  RegExp(
                    r'^(cover|folder|poster)\.',
                    caseSensitive: false,
                  ).hasMatch(file.path.substring('$below$name/'.length)),
            )
            .firstOrNull,
      ),
  ]..sort((a, b) => compareNatural(a.name, b.name));
}

List<LocalUnit> _episodes(
  String series,
  List<FoundFile> videos,
  List<FoundFile> all,
  String home,
) {
  // By the folder and name of the video they are for.
  final subtitles = <String, List<FoundFile>>{};
  for (final file in all) {
    if (!isSubtitlesName(file.path)) continue;
    // "Episode 1.en.srt" is for "Episode 1.mkv" as well.
    var stem = file.path.replaceFirst(_ending, '');
    subtitles.putIfAbsent(stem, () => []).add(file);
    final shorter = stem.replaceFirst(RegExp(r'\.[A-Za-z][A-Za-z-]{1,9}$'), '');
    if (shorter != stem) {
      stem = shorter;
      subtitles.putIfAbsent(stem, () => []).add(file);
    }
  }
  final episodes = <({int season, LocalUnit unit})>[];
  final read = {
    for (final video in videos)
      video: readEpisodeName(video.path, series: series),
  };
  for (final video in videos) {
    final (series: _, :season, :number, :name) = read[video]!;
    final inside = video.path.startsWith(home)
        ? video.path.substring(home.length)
        : video.path;
    final folders = inside.split('/')..removeLast();
    // The folder knows it where the file does not say.
    final of = season ?? folders.map(seasonOf).nonNulls.lastOrNull;
    final others = [
      for (final folder in folders)
        if (seasonOf(folder) == null && isWorthNaming(folder, series)) folder,
    ];
    final own = number == null
        ? (name.isEmpty ? series : name)
        : 'Episode ${number == number.roundToDouble() ? number.round() : number}'
              '${name.isEmpty ? '' : ': $name'}';
    episodes.add((
      season: of ?? 0,
      unit: LocalUnit(
        id: video.path,
        title: [...others, if (of != null) 'Season $of', own].join(', '),
        number: number,
        files: [video, ...?subtitles[video.path.replaceFirst(_ending, '')]],
      ),
    ));
  }
  episodes.sort((a, b) {
    var order = a.season.compareTo(b.season);
    if (order == 0 && a.unit.number != null && b.unit.number != null) {
      order = a.unit.number!.compareTo(b.unit.number!);
    }
    return order == 0 ? compareNatural(a.unit.id, b.unit.id) : order;
  });
  final seasons = {for (final episode in episodes) episode.season};
  // A list counts the episodes of one season, and each season is a title of
  // its own there. So the later ones do not count as episodes of the first.
  final counted = seasons.where((season) => season > 0).firstOrNull ?? 0;
  return [
    for (final (:season, :unit) in episodes)
      // One season needs no name.
      if (seasons.length == 1 && season != 0)
        LocalUnit(
          id: unit.id,
          title: unit.title.replaceFirst('Season $season, ', ''),
          number: unit.number,
          files: unit.files,
        )
      else if (season != counted)
        LocalUnit(id: unit.id, title: unit.title, files: unit.files)
      else
        unit,
  ];
}

/// Folders such as "Specials" say something. The name of the anime does not.
bool isWorthNaming(String folder, String series) =>
    !_plain(folder).toLowerCase().startsWith(_plain(series).toLowerCase());
