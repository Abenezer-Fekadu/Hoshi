import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/card_style.dart';
import 'package:hoshi/app/links.dart';
import 'package:hoshi/app/router.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/haptics.dart';
import 'package:hoshi/core/widgets/cover_flight.dart';
import 'package:hoshi/core/widgets/remote_image.dart';
import 'package:hoshi/core/widgets/title_tile.dart';
import 'package:hoshi/features/media/surprise.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

void main() {
  testWidgets('posters fit in every style, also with large text', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    for (final poster in PosterStyle.values) {
      for (final (scale, shape, place) in [
        (1.0, PosterShape.tall, BadgePlace.bottom),
        (2.0, PosterShape.tall, BadgePlace.top),
        (1.0, PosterShape.square, BadgePlace.top),
        (2.0, PosterShape.square, BadgePlace.bottom),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildTheme(
                Brightness.dark,
                Accent.own,
                style: CardStyle(
                  poster: poster,
                  shape: shape,
                  badgePlace: place,
                  outline: PosterOutline.accent,
                  shadow: PosterShadow.accent,
                  badgeLook: scale > 1 ? BadgeLook.plain : BadgeLook.pill,
                  titles: PosterTitle.centre,
                  corners: Corners.sharp,
                ),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: CustomScrollView(
                  slivers: [
                    TitleGrid(
                      count: 6,
                      itemBuilder: (index) => TitleTile(
                        flight: CoverFlight(
                          from: 'test',
                          id: '$index',
                          title: 'A title that needs more than one line $index',
                          cover: null,
                        ),
                        badge: '3 / 12',
                        progress: .25,
                        isFavourite: index == 0,
                        onTap: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$poster $scale');
        final cover = tester.getSize(find.byType(CoverImage).first);
        final tile = tester.getSize(find.byType(TitleTile).first);
        expect(
          cover.height,
          closeTo(
            (poster == PosterStyle.spine ? tile : cover).width * shape.height,
            .1,
          ),
        );
        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
          reason: '$poster',
        );
      }
    }
  });

  testWidgets('haptics follow the settings', (tester) async {
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
        return null;
      },
    );
    addTearDown(() {
      Haptics.strength = HapticStrength.normal;
    });
    Haptics.done();
    Haptics.turn();
    Haptics.strength = HapticStrength.strong;
    Haptics.done();
    Haptics.refuse();
    Haptics.strength = HapticStrength.light;
    Haptics.choose();
    Haptics.strength = HapticStrength.off;
    Haptics.refuse();
    expect(felt, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
      'HapticFeedbackType.selectionClick',
    ]);
  });

  test('surprises come from what was planned, then from what is new', () {
    CatalogMedia media(int id) => CatalogMedia(
      ids: MediaIds(anilist: id),
      type: MediaType.anime,
      titles: MediaTitles(english: '$id'),
      status: AiringStatus.finished,
    );
    ListItem item(int id, ListStatus status) =>
        ListItem(media(id), ListEntry(id: id, status: status));
    final list = [item(1, ListStatus.completed), item(2, ListStatus.planning)];
    final random = Random(1);
    expect(pickSurprise(list, [media(3)], random)!.ids.anilist, 2);
    expect(
      pickSurprise([list.first], [media(1), media(3)], random)!.ids.anilist,
      3,
    );
    expect(pickSurprise([list.first], [media(1)], random), isNull);
  });

  test('shortcuts lead somewhere', () {
    String? go(String name) => goLink(Uri.parse('hoshi://go/$name'));
    expect(go('new'), Routes.news);
    expect(go('search'), Routes.search());
    expect(go('surprise'), isNull);
  });
}
