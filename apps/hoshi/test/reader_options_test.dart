import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/links.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/open_unit.dart';
import 'package:hoshi/core/widgets/image_store.dart';
import 'package:hoshi/features/reader/cropped_image.dart';
import 'package:hoshi/features/reader/tap_areas.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:source_api/source_api.dart';

void main() {
  test('links to AniList open the title here', () {
    String? to(String link) => siteLink(Uri.parse(link));
    expect(to('https://anilist.co/anime/1/Cowboy-Bebop/'), '/media/anime/1');
    expect(to('https://anilist.co/manga/30002'), '/media/manga/30002');
    expect(to('https://anilist.co/character/40/Luffy'), '/person/character/40');
    expect(to('https://anilist.co/user/someone'), isNull);
    expect(
      to('https://myanimelist.net/anime/5114/Fullmetal'),
      '/mal/anime/5114',
    );
    expect(to('https://www.myanimelist.net/manga/2'), '/mal/manga/2');
    expect(to('https://myanimelist.net/anime.php?id=1'), '/mal/anime/1');
    expect(to('https://myanimelist.net/anime/season/2024/fall'), isNull);
    expect(pastedLink(' https://anilist.co/anime/1 '), '/media/anime/1');
    expect(pastedLink('one piece'), isNull);
    expect(to('https://example.com/anime/1'), isNull);
  });

  test('taps follow the direction and the settings', () {
    String areas(ReadingMode mode, {bool tap = true, bool swap = false}) {
      final preferences = const AppPreferences()
          .having(Settings.readingMode, mode)
          .having(Settings.tapToTurn, tap)
          .having(Settings.swapTaps, swap);
      return [
        for (final x in [.1, .5, .9]) tapAreaAt(x, preferences).name[0],
      ].join();
    }

    expect(areas(ReadingMode.leftToRight), 'bmf');
    expect(areas(ReadingMode.rightToLeft), 'fmb');
    expect(areas(ReadingMode.rightToLeft, swap: true), 'bmf');
    expect(areas(ReadingMode.rightToLeft, tap: false), 'mmm');
    expect(areas(ReadingMode.vertical), 'mmm');
  });

  test('the next chapter can skip what is finished or double', () {
    const units = [
      MediaUnit(id: 'a', title: '1', number: 1),
      MediaUnit(id: 'b', title: '1 again', number: 1),
      MediaUnit(id: 'c', title: '2', number: 2),
      MediaUnit(id: 'd', title: 'Extra'),
      MediaUnit(id: 'e', title: 'Extra'),
    ];
    Set<String> skip({Set<String> done = const {}, bool twice = false}) =>
        unitsToSkip(units, 0, finished: done, duplicates: twice);
    expect(skip(), isEmpty);
    expect(skip(twice: true), {'b'});
    expect(skip(done: {'a', 'c'}), {'c'});
    const entry = MediaEntry(id: '/', type: MediaType.manga, title: 'T');
    final open = OpenUnit(
      key: (sourceId: 's', entryId: '/', type: MediaType.manga),
      details: const MediaDetails(entry: entry, units: units),
      index: 0,
      resumeAt: 0,
      skipped: skip(done: {'c'}, twice: true),
    );
    expect(open.next!.id, 'd');
  });

  test('finds the drawing inside a white border', () {
    const width = 200, height = 300;
    ByteData page(bool Function(int x, int y) ink) {
      final data = ByteData(width * height * 4);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          data.setUint32(
            (y * width + x) * 4,
            ink(x, y) ? 0x101010FF : 0xFFFEFDFF,
          );
        }
      }
      return data;
    }

    expect(
      contentOf(
        page((x, y) => x >= 40 && x < 160 && y >= 50 && y < 280),
        width,
        height,
      ),
      const Rect.fromLTRB(34, 44, 166, 286),
    );
    expect(contentOf(page((_, _) => false), width, height), isNull);
    expect(contentOf(page((_, _) => true), width, height), isNull);
  });

  test('a picture that never arrives is asked for again', () async {
    var asked = 0;
    final client = PatientClient(
      MockClient((request) async {
        asked++;
        expect(request.headers['referer'], 'x');
        if (asked < 3) await Completer<void>().future;
        return http.Response('done', 200);
      }),
      patience: const Duration(milliseconds: 30),
    );
    final uri = Uri.parse('https://example.com/a.png');
    expect((await client.get(uri, headers: {'referer': 'x'})).body, 'done');
    asked = -10;
    await expectLater(
      client.get(uri, headers: {'referer': 'x'}),
      throwsA(isA<http.ClientException>()),
    );
    expect(asked, -7);
  });
}
