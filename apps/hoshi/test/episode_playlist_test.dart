import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/episode_notes.dart';
import 'package:hoshi/core/sources/video_choice.dart';
import 'package:hoshi/features/player/episode_playlist.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

const _key = (sourceId: 's', entryId: 'show', type: MediaType.anime);
const _units = [
  MediaUnit(id: 'e1', title: 'Episode 1'),
  MediaUnit(id: 'e2', title: 'Episode 2'),
];
const _entry = MediaEntry(id: 'show', type: MediaType.anime, title: 'Show');

RemoteFile _file(String name, [Map<String, String> headers = const {}]) =>
    RemoteFile(Uri.parse('https://example.com/$name'), headers: headers);

class _Source implements MediaSource {
  var isEmpty = false;
  var offered = <(String, VideoAudio?)>[];
  var down = <String>{};

  @override
  Future<List<VideoServer>> servers(String unitId) async => [
    for (final (name, audio) in offered)
      VideoServer(id: '$unitId/$name', name: name, audio: audio),
  ];

  @override
  Future<List<VideoStream>> streams(String unitId, {String? server}) async => [
    if (server != null && down.contains(server.split('/').last))
      throw const SourceException('Down')
    else if (server != null)
      VideoStream(file: _file(server), label: '720p')
    else if (!isEmpty)
      for (final label in ['720p', '360p'])
        VideoStream(
          file: _file('$unitId-$label.mp4', {'Referer': 'https://x.com'}),
          label: label,
          subtitles: [
            SubtitleTrack(file: _file('en.vtt'), label: 'English'),
            SubtitleTrack(
              file: _file('fr.vtt', {'Referer': 'https://x.com'}),
              label: 'Français',
            ),
          ],
        ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase database;
  late LibraryRepository library;
  late _Source source;
  late EpisodePlaylist playlist;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    library = LibraryRepository(database);
    source = _Source();
    playlist = EpisodePlaylist(
      titleKey: _key,
      details: const MediaDetails(entry: _entry, units: _units),
      source: () async => source,
      library: library,
      downloaded: (_) async => null,
      client: MockClient(
        (request) async => http.Response(
          'WEBVTT',
          request.headers['Referer'] == null ? 403 : 200,
        ),
      ),
    );
  });
  tearDown(() => database.close());

  test(
    'the first quality and subtitles are used until one is chosen',
    () async {
      final item = await playlist.prepare(playlist.items.first);
      expect(item.src, 'https://example.com/e1-720p.mp4');
      expect(item.headers, {'Referer': 'https://x.com'});
      expect(item.textTracks.map((t) => t.isDefault), [true, false]);
    },
  );

  test('choices carry over to the next episode', () async {
    await playlist.prepare(playlist.items.first);
    playlist
      ..quality = '360p'
      ..subtitles = (label: null);
    final item = await playlist.prepare(playlist.items.last);
    expect(item.src, 'https://example.com/e2-360p.mp4');
    expect(item.textTracks.any((t) => t.isDefault), isFalse);
  });

  test('subtitles that need headers are downloaded with them', () async {
    final item = await playlist.prepare(playlist.items.first);
    expect(item.textTracks.map((t) => t.content), [null, 'WEBVTT']);
  });

  test('an episode resumes from the library', () async {
    await library.saveProgress(
      key: _key,
      entry: _entry,
      unit: _units.last,
      position: 90,
      total: 600,
      completed: false,
    );
    expect(
      (await playlist.prepare(playlist.items.last)).startTime,
      const Duration(seconds: 90),
    );
    expect(
      (await playlist.prepare(playlist.items.first)).startTime,
      Duration.zero,
    );
  });

  test('servers that do not answer are passed over', () async {
    source
      ..offered = [
        ('A', VideoAudio.dub),
        ('B', VideoAudio.sub),
        ('C', VideoAudio.sub),
      ]
      ..down = {'B'};
    final first = await playlist.prepare(playlist.items.first);
    expect(first.src, endsWith('/e1/C'), reason: 'subtitled ones come first');
    expect(playlist.failed.single.name, 'B');

    playlist.chooseServer(playlist.servers.first);
    expect((await playlist.prepare(playlist.items.first)).src, endsWith('A'));
    // The choice also counts for the next episode.
    expect((await playlist.prepare(playlist.items.last)).src, endsWith('e2/A'));

    // A video that turns out not to play.
    expect(playlist.giveUpOnServer(), isTrue);
    expect((await playlist.prepare(playlist.items.last)).src, endsWith('e2/C'));
    expect(playlist.giveUpOnServer(), isFalse);
    // Trying again starts over.
    expect((await playlist.prepare(playlist.items.last)).src, endsWith('e2/A'));
  });

  test('tells the player what the episodes are about', () async {
    await library.saveProgress(
      key: _key,
      entry: _entry,
      unit: _units.first,
      position: 30,
      total: 120,
      completed: false,
    );
    playlist.describe(
      EpisodeNotes.merge((minutes: 24, episodes: const []), null),
      await library.watchProgress(_key).first,
      day: (date) => '$date',
    );
    // It stays when the video is found.
    final first = await playlist.prepare(playlist.items.first);
    expect(first.src, isNotEmpty);
    expect(first.duration, const Duration(minutes: 24));
    expect(first.progress, .25);
    expect(playlist.items.last.progress, isNull);
  });

  test('the quality to begin with', () {
    String? begin(VideoQuality quality, List<int?> heights) => chooseStream([
      for (final height in heights)
        VideoStream(file: _file('$height'), label: '$height', height: height),
    ], quality)?.label;
    const all = [1080, 720, 480, 360];
    expect(begin(VideoQuality.best, all), '1080');
    expect(begin(VideoQuality.p720, all), '720');
    expect(begin(VideoQuality.p480, [1080, 720]), '720');
    expect(begin(VideoQuality.small, all), '360');
    // The extension's own order counts while it is small enough.
    expect(begin(VideoQuality.p1080, [480, 720]), '480');
    expect(begin(VideoQuality.p720, [null, null]), 'null');
    expect(begin(VideoQuality.p720, []), isNull);
  });

  test('an episode without video says so', () async {
    source.isEmpty = true;
    await expectLater(
      playlist.prepare(playlist.items.first),
      throwsA(isA<SourceException>()),
    );
  });
}
