import 'package:source_api/source_api.dart';

import '../preferences/preferences.dart';

/// The order to try [servers] in: the one [chosen] before, then those with the
/// [audio] the person prefers, then as the extension lists them.
List<VideoServer> inOrderOfChoice(
  List<VideoServer> servers, {
  required String? chosen,
  required VideoAudio audio,
}) {
  int rank(VideoServer server) => server.label == chosen
      ? 0
      : server.audio == audio
      ? 1
      : 2;
  return [
    for (final wanted in [0, 1, 2])
      ...servers.where((server) => rank(server) == wanted),
  ];
}

/// The version to begin with. Extensions list the best one first, so that is
/// taken unless it is larger than the person wants.
VideoStream? chooseStream(List<VideoStream> streams, VideoQuality quality) {
  final limit = quality.height;
  final first = streams.firstOrNull;
  if (limit == null || (first?.height ?? limit + 1) <= limit) return first;
  final known = [
    for (final stream in streams)
      if (stream.height != null) stream,
  ];
  if (known.isEmpty) return first;
  final small = known.where((stream) => stream.height! <= limit);
  return small.isEmpty
      ? known.reduce((a, b) => b.height! < a.height! ? b : a)
      : small.reduce((a, b) => b.height! > a.height! ? b : a);
}
