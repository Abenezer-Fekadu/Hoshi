/// Reads the playlists of videos that sites send in small pieces (HLS).
library;

/// One version of a video, such as the one in 720p.
class HlsVersion {
  const HlsVersion(
    this.url, {
    this.height,
    this.bitrate = 0,
    this.sounds = const [],
    this.info = '',
  });

  /// The list of its pieces.
  final Uri url;
  final int? height;

  /// In bits per second.
  final int bitrate;

  /// Sound that is kept apart from the picture.
  final List<HlsSound> sounds;

  /// How the playlist describes it, for writing one of our own.
  final String info;

  String get label => height != null
      ? '${height}p'
      : bitrate > 0
      ? '${(bitrate / 1000000).toStringAsFixed(1)} Mbit/s'
      : 'Video';
}

class HlsSound {
  const HlsSound(this.url, {required this.name, this.language, this.first});

  final Uri url;
  final String name;
  final String? language;

  /// Whether it is the one to begin with.
  final bool? first;
}

/// Bytes [from] to [until], the last one not included.
typedef HlsRange = ({int from, int until});

/// Something to fetch.
class HlsPart {
  const HlsPart(this.url, [this.range]);

  final Uri url;
  final HlsRange? range;

  @override
  bool operator ==(Object other) =>
      other is HlsPart && other.url == url && other.range == range;

  @override
  int get hashCode => Object.hash(url, range);
}

/// A line of a list of pieces: words to keep as they are, or a part with what
/// its line says around the address.
class HlsLine {
  const HlsLine(this.text) : part = null, kind = null;
  const HlsLine.of(HlsPart this.part, HlsKind this.kind, [this.text = '']);

  final String text;
  final HlsPart? part;
  final HlsKind? kind;
}

enum HlsKind { piece, start, key }

/// The pieces of one version, in their order.
class HlsPieces {
  const HlsPieces(this.lines, this.length);

  final List<HlsLine> lines;
  final Duration length;

  /// Without repeating those that several pieces share.
  Set<HlsPart> get parts => {for (final line in lines) ?line.part};

  bool get isLocked => lines.any((line) => line.kind == HlsKind.key);
}

/// Why a playlist cannot be kept.
class HlsProblem implements Exception {
  const HlsProblem(this.message);

  final String message;
}

bool isHls(String text) => text.trimLeft().startsWith('#EXTM3U');

/// The versions in a playlist, the best one first. Empty for one that lists
/// the pieces themselves.
List<HlsVersion> readVersions(String text, Uri from) {
  final sounds = <String, List<HlsSound>>{};
  final found = <HlsVersion>[];
  String? pending;
  for (final line in _lines(text)) {
    if (line.startsWith('#EXT-X-MEDIA:')) {
      final about = _attributes(line);
      final uri = about['URI'];
      if (about['TYPE'] != 'AUDIO' || uri == null) continue;
      (sounds[about['GROUP-ID'] ?? ''] ??= []).add(
        HlsSound(
          from.resolve(uri),
          name: about['NAME'] ?? 'Audio',
          language: about['LANGUAGE'],
          first: about['DEFAULT'] == 'YES',
        ),
      );
    } else if (line.startsWith('#EXT-X-STREAM-INF:')) {
      pending = line;
    } else if (!line.startsWith('#') && pending != null) {
      final about = _attributes(pending);
      final size = about['RESOLUTION']?.split('x');
      found.add(
        HlsVersion(
          from.resolve(line),
          height: size?.length == 2 ? int.tryParse(size![1]) : null,
          bitrate:
              int.tryParse(
                about['AVERAGE-BANDWIDTH'] ?? about['BANDWIDTH'] ?? '',
              ) ??
              0,
          sounds: [HlsSound(from.resolve(line), name: about['AUDIO'] ?? '')],
          info: [
            for (final key in ['BANDWIDTH', 'RESOLUTION'])
              if (about[key] case final value?) '$key=$value',
            if (about['CODECS'] case final value?) 'CODECS="$value"',
          ].join(','),
        ),
      );
      pending = null;
    }
  }
  // The sounds may be listed after the versions that use them.
  final all =
      [
        for (final version in found)
          HlsVersion(
            version.url,
            height: version.height,
            bitrate: version.bitrate,
            info: version.info,
            sounds: sounds[version.sounds.first.name] ?? const [],
          ),
      ]..sort((a, b) {
        final order = (b.height ?? 0).compareTo(a.height ?? 0);
        return order == 0 ? b.bitrate.compareTo(a.bitrate) : order;
      });
  // Of those that look the same to people, the best one.
  final labels = <String>{};
  final seen = all.any((version) => version.height != null);
  return [
    for (final version in all)
      // Next to those with a picture, the others are only sound.
      if ((version.height != null || !seen) && labels.add(version.label))
        version,
  ];
}

HlsPieces readPieces(String text, Uri from) {
  final lines = <HlsLine>[];
  var seconds = 0.0;
  var ends = false;
  ({int length, int? at})? range;
  Uri? before;
  var next = 0;

  HlsPart part(Uri url, ({int length, int? at})? range) {
    if (range == null) return HlsPart(url);
    final start = range.at ?? (url == before ? next : 0);
    before = url;
    next = start + range.length;
    return HlsPart(url, (from: start, until: next));
  }

  for (final line in _lines(text)) {
    if (!line.startsWith('#')) {
      lines.add(HlsLine.of(part(from.resolve(line), range), HlsKind.piece));
      range = null;
    } else if (line.startsWith('#EXT-X-BYTERANGE:')) {
      range = _range(line.split(':')[1]);
    } else if (line.startsWith('#EXT-X-MAP:')) {
      final about = _attributes(line);
      final uri = about['URI'];
      if (uri == null) continue;
      final given = about['BYTERANGE'];
      final bytes = given == null ? null : _range(given);
      lines.add(
        HlsLine.of(
          HlsPart(
            from.resolve(uri),
            bytes == null
                ? null
                : (from: bytes.at ?? 0, until: (bytes.at ?? 0) + bytes.length),
          ),
          HlsKind.start,
          '#EXT-X-MAP:URI="@"',
        ),
      );
    } else if (line.startsWith('#EXT-X-KEY:')) {
      final about = _attributes(line);
      final method = about['METHOD'], uri = about['URI'];
      if (method == 'NONE') {
        lines.add(HlsLine(line));
        continue;
      }
      if (method != 'AES-128' ||
          uri == null ||
          (about['KEYFORMAT'] ?? 'identity') != 'identity') {
        throw const HlsProblem('This video is protected against copying.');
      }
      lines.add(
        HlsLine.of(
          HlsPart(from.resolve(uri)),
          HlsKind.key,
          '#EXT-X-KEY:METHOD=AES-128,URI="@"'
          '${about['IV'] == null ? '' : ',IV=${about['IV']}'}',
        ),
      );
    } else {
      if (line.startsWith('#EXTINF:')) {
        seconds += double.tryParse(line.substring(8).split(',').first) ?? 0;
      } else if (line == '#EXT-X-ENDLIST') {
        ends = true;
      }
      if (_kept.any(line.startsWith)) lines.add(HlsLine(line));
    }
  }
  if (!ends) {
    throw const HlsProblem('This video is still being broadcast.');
  }
  if (!lines.any((line) => line.kind == HlsKind.piece)) {
    throw const HlsProblem('This episode has no video.');
  }
  return HlsPieces(lines, Duration(milliseconds: (seconds * 1000).round()));
}

/// [pieces] once more, with the names their parts have on this device.
String writePieces(HlsPieces pieces, Map<HlsPart, String> names) => [
  for (final line in pieces.lines)
    if (line.part case final part?)
      line.text.isEmpty
          ? names[part]!
          : line.text.replaceFirst('@', names[part]!)
    else
      line.text,
  '',
].join('\n');

/// A playlist for one [version] whose sounds are in files of their own.
String writeVersion(HlsVersion version, String video, List<String> sounds) => [
  '#EXTM3U',
  '#EXT-X-VERSION:6',
  for (final (index, sound) in version.sounds.indexed)
    [
      '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="sound"',
      'NAME="${sound.name}"',
      if (sound.language != null) 'LANGUAGE="${sound.language}"',
      if (sound.first ?? false) 'DEFAULT=YES',
      'AUTOSELECT=YES',
      'URI="${sounds[index]}"',
    ].join(','),
  '#EXT-X-STREAM-INF:${version.info},AUDIO="sound"',
  video,
  '',
].join('\n');

const _kept = [
  '#EXTM3U',
  '#EXTINF:',
  '#EXT-X-VERSION',
  '#EXT-X-TARGETDURATION',
  '#EXT-X-MEDIA-SEQUENCE',
  '#EXT-X-DISCONTINUITY',
  '#EXT-X-PLAYLIST-TYPE',
  '#EXT-X-INDEPENDENT-SEGMENTS',
  '#EXT-X-ENDLIST',
];

Iterable<String> _lines(String text) => text
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty);

({int length, int? at}) _range(String text) {
  final [length, ...at] = text.split('@');
  return (
    length: int.parse(length.trim()),
    at: at.isEmpty ? null : int.parse(at.first.trim()),
  );
}

final _attribute = RegExp('([A-Z0-9-]+)=("[^"]*"|[^,]*)');

Map<String, String> _attributes(String line) => {
  for (final match in _attribute.allMatches(line, line.indexOf(':') + 1))
    match[1]!: match[2]!.replaceAll('"', ''),
};
