import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/links.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/sources/link_finder.dart';
import 'package:hoshi/core/sources/open_unit.dart';
import 'package:hoshi/core/widgets/image_store.dart';
import 'package:hoshi/features/reader/cropped_image.dart';
import 'package:hoshi/features/reader/page_colors.dart';
import 'package:hoshi/features/reader/page_loading.dart';
import 'package:hoshi/features/reader/reader_look.dart';
import 'package:hoshi/features/reader/reader_screen.dart';
import 'package:hoshi/features/reader/tap_areas.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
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
    expect(_pasted(' https://anilist.co/anime/1 '), '/media/anime/1');
    expect(_pasted('one piece'), isNull);
    expect(to('https://example.com/anime/1'), isNull);
  });

  test('taps follow the direction and the settings', () {
    String areas(
      ReaderDirection direction, {
      ReaderLayout layout = ReaderLayout.paged,
      bool tap = true,
      bool swap = false,
    }) {
      final preferences = const AppPreferences()
          .having(Settings.tapToTurn, tap)
          .having(Settings.swapTaps, swap);
      return [
        for (final x in [.1, .5, .9])
          tapAreaAt(
            Offset(x, .5),
            ReaderLook(layout, direction),
            preferences,
          ).name[0],
      ].join();
    }

    const left = ReaderDirection.rightToLeft;
    expect(areas(ReaderDirection.leftToRight), 'bmf');
    expect(areas(ReaderDirection.down), 'bmf');
    expect(areas(left), 'fmb');
    expect(areas(left, layout: ReaderLayout.flowing), 'fmb');
    expect(areas(left, swap: true), 'bmf');
    expect(areas(left, tap: false), 'mmm');
    expect(areas(ReaderDirection.down, layout: ReaderLayout.strip), 'mmm');
  });

  test('the page can be divided for taps in other ways', () {
    String rows(
      TapZones zones, {
      bool mirrored = false,
      bool flipped = false,
    }) => [
      for (var row = 0; row < 3; row++)
        [
          for (var column = 0; column < 3; column++)
            tapAreaOf(
              zones,
              column,
              row,
              mirrored: mirrored,
              flipped: flipped,
            ).name[0],
        ].join(),
    ].join(' ');
    expect(rows(TapZones.sides), 'bmf bmf bmf');
    expect(rows(TapZones.corner), 'bbb bmf fff');
    expect(rows(TapZones.corner, mirrored: true), 'bbb fmb fff');
    expect(rows(TapZones.wide), 'mmm bff bff');
    expect(rows(TapZones.wide, flipped: true), 'bff bff mmm');
    expect(rows(TapZones.edges), 'fmf fmf fbf');
    // A long strip only listens to taps when it is asked to.
    const strip = ReaderLook.webtoon;
    final on = const AppPreferences().having(Settings.stripTaps, true);
    expect(tapAreaAt(const Offset(.9, .5), strip, on), TapArea.forward);
  });

  test('the camera takes no more than its edge', () {
    ui.DisplayFeature camera(double l, double t, double r, double b) =>
        ui.DisplayFeature(
          bounds: Rect.fromLTRB(l, t, r, b),
          type: ui.DisplayFeatureType.cutout,
          state: ui.DisplayFeatureState.unknown,
        );
    const upright = Size(400, 860);
    expect(
      cameraInsets(upright, [camera(180, 0, 220, 36)]),
      const EdgeInsets.only(top: 36),
    );
    expect(
      cameraInsets(upright.flipped, [camera(0, 180, 36, 220)]),
      const EdgeInsets.only(left: 36),
    );
    // In a corner, along the shorter way.
    expect(
      cameraInsets(upright.flipped, [camera(824, 0, 860, 90)]),
      const EdgeInsets.only(right: 36),
    );
    expect(cameraInsets(upright, const []), EdgeInsets.zero);
  });

  test('colors around the pages match those of the pages', () {
    const page = Color(0xFFFFFFFF);
    expect(const PageColors().isPlain, isTrue);
    expect(const PageColors().of(page), page);
    final dim = const PageColors(brightness: .5).of(page);
    expect((dim.r, dim.g, dim.b), (.5, .5, .5));
    final sepia = const PageColors(tint: Tint.sepia, strength: 1).of(page);
    expect(sepia.b, closeTo(Tint.sepia.color.b, .001));
    final gray = const PageColors(gray: true).of(const Color(0xFFFF0000));
    expect((gray.r, gray.g), (gray.b, gray.b));
    expect(Paper.auto.under(ui.Brightness.light), Paper.white);
    expect(Paper.cream.under(ui.Brightness.dark), Paper.cream);
  });

  testWidgets('a wide page is cut in two', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 20, 10),
          Paint()..color = const Color(0xFFFF0000),
        )
        ..drawRect(
          const Rect.fromLTWH(20, 0, 20, 10),
          Paint()..color = const Color(0xFF0000FF),
        );
      final wide = await recorder.endRecording().toImage(40, 10);
      Future<(int, int, int)> cut({required bool rightFirst}) async {
        final image = await SplitImage(
          const AssetImage('none'),
          rightFirst: rightFirst,
        ).edit(wide);
        final pixels = (await image!.toByteData())!;
        return (image.width, image.height, pixels.getUint32(0));
      }

      expect(await cut(rightFirst: false), (20, 20, 0xFF0000FF));
      expect(await cut(rightFirst: true), (20, 20, 0x0000FFFF));
      final tall = await SplitImage(const AssetImage('none'), rightFirst: true)
          .edit(
            (await SplitImage(
              const AssetImage('none'),
              rightFirst: true,
            ).edit(wide))!,
          );
      expect(tall, isNull);
    });
  });

  test('what was one setting before is kept', () {
    AppPreferences of(Map<String, String> values) =>
        AppPreferences(renewed(values));
    expect(ReaderLook.of(of({'readingMode': 'vertical'})), ReaderLook.webtoon);
    expect(
      ReaderLook.of(of({'readingMode': 'leftToRight'})),
      const ReaderLook(ReaderLayout.paged, ReaderDirection.leftToRight),
    );
    // Only until something else is chosen.
    expect(
      of({'readingMode': 'vertical', 'reader.layout': 'flowing'})
          .get(Settings.readerLayout),
      ReaderLayout.flowing,
    );
    expect(of({'player.skipIntros': 'true'}).get(Settings.skipEndings), isTrue);
    expect(of({}).get(Settings.skipEndings), isFalse);
  });

  test('a title can open in its own way', () {
    const title = (sourceId: 's', entryId: '/a', type: MediaType.manga);
    const look = ReaderLook(ReaderLayout.flowing, ReaderDirection.up);
    const none = AppPreferences();
    expect(ownLook(none, title), isNull);
    final set = none.having(settingOfLook(title), look.encode());
    expect(ownLook(set, title), look);
    expect(ownLook(set.having(settingOfLook(title), ''), title), isNull);
    expect(isStripShaped(1.45), isFalse);
    expect(isStripShaped(4), isTrue);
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

  test('says how much of a picture is there', () async {
    final uri = Uri.parse('https://example.com/a.png');
    final arriving = Arriving();
    final seen = <Arrived?>[];
    arriving.addListener(() => seen.add(arriving[uri]));
    http.Client client(int? length) => PatientClient(
      MockClient.streaming(
        (_, _) async => http.StreamedResponse(
          Stream.fromIterable([List.filled(50, 0), List.filled(150, 0)]),
          200,
          contentLength: length,
        ),
      ),
      arriving: arriving,
    );
    expect((await client(200).get(uri)).bodyBytes, hasLength(200));
    expect(seen, [(bytes: 50, of: 200), (bytes: 200, of: 200), null]);
    expect(arriving[uri], isNull);

    // Some sites do not say, or count what they sent packed.
    seen.clear();
    await client(null).get(uri);
    expect(seen.first, (bytes: 50, of: null));
    seen.clear();
    await client(60).get(uri);
    expect(seen[1], (bytes: 200, of: null));
  });

  testWidgets('a page shows its percentage while it loads', (tester) async {
    final uri = Uri.parse('https://example.com/b.png');
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: PageLoading(uri, number: 7))),
    );
    expect(find.text('Page 7'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    pagesArriving.report(uri, (bytes: 420, of: 1000));
    await tester.pumpAndSettle();
    expect(find.text('42%'), findsOneWidget);
    // It stays while the picture is made.
    pagesArriving.end(uri);
    await tester.pump();
    expect(find.text('42%'), findsOneWidget);
  });
}

String? _pasted(String text) => switch (webAddress(text)) {
  final link? => siteLink(link),
  _ => null,
};
