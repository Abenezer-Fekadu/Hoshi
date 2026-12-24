import 'dart:convert';

import 'package:source_api/source_api.dart';

/// What a finished download consists of. Names are relative to its folder,
/// which can move between versions of the app.
class DownloadedFiles {
  const DownloadedFiles({
    this.pages = const [],
    this.video,
    this.label = '',
    this.subtitles = const [],
  });

  factory DownloadedFiles.fromText(String text) {
    final json = jsonDecode(text) as Map;
    return DownloadedFiles(
      pages: (json['pages'] as List).cast(),
      video: json['video'] as String?,
      label: json['label'] as String,
      subtitles: [
        for (final track in json['subtitles'] as List)
          (
            name: track['name'] as String,
            label: track['label'] as String,
            language: track['language'] as String?,
          ),
      ],
    );
  }

  final List<String> pages;
  final String? video;

  /// Which version of the video it is, such as "720p".
  final String label;
  final List<({String name, String label, String? language})> subtitles;

  String toText() => jsonEncode({
    'pages': pages,
    'video': video,
    'label': label,
    'subtitles': [
      for (final (:name, :label, :language) in subtitles)
        {'name': name, 'label': label, 'language': language},
    ],
  });
}

/// The streams of an episode, for a [folder] that has them.
List<VideoStream> streamsIn(Uri folder, DownloadedFiles files) => [
  VideoStream(
    file: RemoteFile(folder.resolve(files.video!)),
    label: files.label,
    subtitles: [
      for (final (:name, :label, :language) in files.subtitles)
        SubtitleTrack(
          file: RemoteFile(folder.resolve(name)),
          label: label,
          language: language,
        ),
    ],
  ),
];
