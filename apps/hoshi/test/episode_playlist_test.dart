import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/library_repository.dart';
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

  @override
  Future<List<VideoStream>> streams(String unitId) async => [
    if (!isEmpty)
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

  test('an episode without video says so', () async {
    source.isEmpty = true;
    await expectLater(
      playlist.prepare(playlist.items.first),
      throwsA(isA<SourceException>()),
    );
  });
}
