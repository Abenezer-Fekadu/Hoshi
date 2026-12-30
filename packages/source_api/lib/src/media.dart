import '../json.dart';
import 'dates.dart';
import 'reading_order.dart';

enum MediaType {
  anime,
  manga;

  static MediaType parse(Object? value) => switch (value) {
    'anime' => anime,
    'manga' => manga,
    _ => throw FormatException('type must be "anime" or "manga", got: $value'),
  };
}

/// A URL plus the HTTP headers needed to load it (many sites check Referer).
class RemoteFile {
  const RemoteFile(this.url, {this.headers = const {}});

  factory RemoteFile.fromJson(Object? value) {
    final json = asJson(value, 'file');
    return RemoteFile(json.httpUri('url'), headers: json.stringMap('headers'));
  }

  final Uri url;
  final Map<String, String> headers;
}

/// One title in a list: just enough to draw a poster.
class MediaEntry {
  const MediaEntry({
    required this.id,
    required this.type,
    required this.title,
    this.cover,
  });

  factory MediaEntry.fromJson(Object? value) {
    final json = asJson(value, 'entry');
    final cover = json['cover'];
    return MediaEntry(
      id: json.string('id'),
      type: MediaType.parse(json['type']),
      title: json.string('title'),
      // A bare string is accepted because most covers need no headers.
      cover: switch (cover) {
        null || '' => null,
        String() => RemoteFile(json.httpUri('cover')),
        _ => RemoteFile.fromJson(cover),
      },
    );
  }

  /// Meaningful only to the source that produced it. Usually a URL path.
  final String id;
  final MediaType type;
  final String title;
  final RemoteFile? cover;
}

class MediaPage {
  const MediaPage({required this.entries, required this.hasNextPage});

  factory MediaPage.fromJson(Object? value) {
    final json = asJson(value, 'page');
    return MediaPage(
      entries: json.list('entries').map(MediaEntry.fromJson).toList(),
      hasNextPage: json['hasNextPage'] == true,
    );
  }

  final List<MediaEntry> entries;
  final bool hasNextPage;
}

enum PublishStatus { ongoing, completed, hiatus, unknown }

/// An episode or a chapter.
class MediaUnit {
  const MediaUnit({
    required this.id,
    required this.title,
    this.number,
    this.volume,
    this.publishedAt,
    this.image,
    this.description,
    this.length,
    this.webUrl,
  });

  factory MediaUnit.fromJson(Object? value) {
    final json = asJson(value, 'unit');
    final minutes = json.numberOrNull('minutes');
    return MediaUnit(
      id: json.string('id'),
      title: json.string('title'),
      number: json.numberOrNull('number'),
      volume: json.numberOrNull('volume'),
      publishedAt: readDate(json['publishedAt']),
      image: switch (json['image']) {
        null => null,
        String() => RemoteFile(json.httpUri('image')),
        final image => RemoteFile.fromJson(image),
      },
      description: json.stringOrNull('description'),
      length: minutes == null || minutes <= 0
          ? null
          : Duration(seconds: (minutes * 60).round()),
      webUrl: json.httpUriOrNull('webUrl'),
    );
  }

  MediaUnit withNumber(double number) => MediaUnit(
    id: id,
    title: title,
    number: number,
    volume: volume,
    publishedAt: publishedAt,
    image: image,
    description: description,
    length: length,
    webUrl: webUrl,
  );

  final String id;
  final String title;

  /// A double because "chapter 10.5" is common.
  final double? number;

  /// The volume it is, or is part of.
  final double? volume;
  final DateTime? publishedAt;

  /// A picture from an episode.
  final RemoteFile? image;

  /// What happens in it.
  final String? description;

  /// How long an episode is.
  final Duration? length;

  /// Its own page in a browser.
  final Uri? webUrl;
}

/// Everything shown on a title's own page.
class MediaDetails {
  const MediaDetails({
    required this.entry,
    this.description,
    this.author,
    this.genres = const [],
    this.status = PublishStatus.unknown,
    this.webUrl,
    this.units = const [],
  });

  factory MediaDetails.fromJson(Object? value) {
    final json = asJson(value, 'details');
    return MediaDetails(
      entry: MediaEntry.fromJson(json),
      description: json.stringOrNull('description'),
      author: json.stringOrNull('author'),
      genres: json.strings('genres'),
      status:
          PublishStatus.values.asNameMap()[json['status']] ??
          PublishStatus.unknown,
      webUrl: json.httpUriOrNull('webUrl'),
      units: inReadingOrder(
        json.list('units').map(MediaUnit.fromJson).toList(),
      ),
    );
  }

  /// With its [entry] changed.
  MediaDetails withEntry(MediaEntry Function(MediaEntry entry) change) =>
      MediaDetails(
        entry: change(entry),
        description: description,
        author: author,
        genres: genres,
        status: status,
        webUrl: webUrl,
        units: units,
      );

  final MediaEntry entry;
  final String? description;
  final String? author;
  final List<String> genres;
  final PublishStatus status;
  final Uri? webUrl;

  /// In reading or watching order, first one first.
  final List<MediaUnit> units;
}

class SubtitleTrack {
  const SubtitleTrack({required this.file, required this.label, this.language});

  factory SubtitleTrack.fromJson(Object? value) {
    final json = asJson(value, 'subtitle');
    return SubtitleTrack(
      file: RemoteFile.fromJson(value),
      label: json.string('label'),
      language: json.stringOrNull('language'),
    );
  }

  final RemoteFile file;
  final String label;
  final String? language;
}

/// What is spoken in a video, compared with the original.
enum VideoAudio {
  sub('Subtitled'),
  dub('Dubbed'),
  raw('Original');

  const VideoAudio(this.label);

  final String label;
}

/// A place that hosts an episode. Its [VideoStream]s are asked for only once
/// it is chosen, because each place usually costs a request or two.
class VideoServer {
  const VideoServer({
    required this.id,
    required this.name,
    this.audio,
    this.language,
  });

  factory VideoServer.fromJson(Object? value) {
    final json = asJson(value, 'server');
    return VideoServer(
      id: json.string('id'),
      name: json.string('name'),
      audio: VideoAudio.values.asNameMap()[json['audio']],
      language: json.stringOrNull('language')?.toLowerCase(),
    );
  }

  /// Belongs to one episode. [label] is what stays the same between them.
  final String id;
  final String name;
  final VideoAudio? audio;

  /// The code of what is spoken or, when subtitled, written. Null when the
  /// site does not say.
  final String? language;

  String get label => audio == null ? name : '$name, ${audio!.label}';
}

/// One playable version of an episode.
class VideoStream {
  const VideoStream({
    required this.file,
    required this.label,
    this.height,
    this.subtitles = const [],
  });

  factory VideoStream.fromJson(Object? value) {
    final json = asJson(value, 'stream');
    final label = json.string('label');
    return VideoStream(
      file: RemoteFile.fromJson(value),
      label: label,
      height:
          json.numberOrNull('height')?.toInt() ??
          int.tryParse(_height.firstMatch(label)?[1] ?? ''),
      subtitles: json.list('subtitles').map(SubtitleTrack.fromJson).toList(),
    );
  }

  /// "1080p" says how tall a video is.
  static final _height = RegExp(r'\b(\d{3,4})p', caseSensitive: false);

  final RemoteFile file;
  final String label;
  final int? height;
  final List<SubtitleTrack> subtitles;
}
