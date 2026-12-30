import 'package:source_api/source_api.dart';

import '../preferences/preferences.dart';

/// A server by its name, and whether it is used.
typedef KnownServer = ({String name, bool on});

/// What the person set about servers.
class ServerChoice {
  const ServerChoice({this.known = const [], this.languages = const {}});

  factory ServerChoice.of(AppPreferences preferences) => ServerChoice(
    known: readServers(preferences.get(Settings.servers)),
    languages: preferences
        .get(Settings.serverLanguages)
        .split(',')
        .where((code) => code.isNotEmpty)
        .toSet(),
  );

  /// In the order to try them.
  final List<KnownServer> known;

  /// Empty for all of them.
  final Set<String> languages;

  int placeOf(VideoServer server) {
    final place = known.indexWhere((other) => _same(other.name, server.name));
    return place < 0 ? known.length : place;
  }

  /// Without those that are switched off and, if others are left, those in
  /// other languages. Throws when that is all of them, because playing one of
  /// them anyway would be a surprise.
  List<VideoServer> allowed(List<VideoServer> servers) {
    final on = [
      for (final server in servers)
        if (known.every((k) => k.on || !_same(k.name, server.name))) server,
    ];
    if (on.isEmpty && servers.isNotEmpty) {
      throw const SourceException(
        'All servers of this episode are switched off. Switch one on in '
        'Settings, Servers.',
      );
    }
    if (languages.isEmpty) return on;
    final spoken = [
      for (final server in on)
        if (server.language == null ||
            languages.contains(server.language!.split('-').first))
          server,
    ];
    return spoken.isEmpty ? on : spoken;
  }
}

bool _same(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

/// One on a line, with a minus before those that are off and a plus before
/// the others.
List<KnownServer> readServers(String text) => [
  for (final line in text.split('\n'))
    if (line.length > 1) (name: line.substring(1), on: line[0] != '-'),
];

String writeServers(List<KnownServer> servers) => [
  for (final (:name, :on) in servers)
    '${on ? '+' : '-'}${name.replaceAll('\n', ' ')}',
].join('\n');

/// Remembers servers that were not met before, so that they can be arranged.
Future<void> learnServers(
  PreferencesNotifier preferences,
  List<VideoServer> servers,
) async {
  final known = readServers(preferences.current.get(Settings.servers));
  final all = [...known];
  for (final server in servers) {
    final name = server.name.trim();
    if (name.isNotEmpty && all.every((other) => !_same(other.name, name))) {
      all.add((name: name, on: true));
    }
  }
  if (all.length > known.length) {
    await preferences.set(Settings.servers, writeServers(all));
  }
}

/// The order to try [servers] in: the one [chosen] before, then those with the
/// [audio] the person prefers, each in the person's order and then as the
/// extension lists them.
List<VideoServer> inOrderOfChoice(
  List<VideoServer> servers, {
  required String? chosen,
  required VideoAudio audio,
  ServerChoice choice = const ServerChoice(),
}) {
  int rank(VideoServer server) => server.label == chosen
      ? 0
      : server.audio == audio
      ? 1
      : 2;
  final indexed = servers.indexed.toList()
    ..sort((a, b) {
      var order = rank(a.$2).compareTo(rank(b.$2));
      if (order == 0) {
        order = choice.placeOf(a.$2).compareTo(choice.placeOf(b.$2));
      }
      return order == 0 ? a.$1.compareTo(b.$1) : order;
    });
  return [for (final (_, server) in indexed) server];
}

/// The version to begin with. Extensions list the best one first, so that is
/// taken unless it is larger than the person wants.
VideoStream? chooseStream(List<VideoStream> streams, VideoQuality quality) =>
    chooseUpTo(quality.height, streams);

/// The one [wanted] by its name or, where there is none, the closest that is
/// not larger.
VideoStream? chooseNamed(String wanted, List<VideoStream> streams) =>
    streams.where((stream) => stream.label == wanted).firstOrNull ??
    chooseUpTo(
      int.tryParse(RegExp(r'(\d{3,4})p').firstMatch(wanted)?[1] ?? ''),
      streams,
    );

/// The best of [streams] with a picture not taller than [limit].
VideoStream? chooseUpTo(int? limit, List<VideoStream> streams) {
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
