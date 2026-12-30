import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/preferences.dart';
import '../../../core/sources/source_providers.dart';
import '../../reader/reader_look.dart';
import '../settings_widgets.dart';

class ReaderSettingsPage extends StatelessWidget {
  const ReaderSettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const SettingsScaffold(title: 'Reader', children: [ReaderSettings()]);
}

/// Also opened from inside the reader.
class ReaderSettings extends ConsumerWidget {
  const ReaderSettings({super.key, this.title, this.webtoon = false});

  /// What is being read, so that it can be different from the others.
  final TitleKey? title;

  /// Whether [title] opens as a long strip because it is a webtoon.
  final bool webtoon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = this.title;
    final own = title == null
        ? null
        : ref.watch(preferencesProvider.select((p) => ownLook(p, title)));
    final common = ref.watch(preferencesProvider.select(ReaderLook.of));
    final look = own ?? (webtoon ? ReaderLook.webtoon : common);
    final apart = own != null || webtoon;
    void change(ReaderLook look) {
      if (apart) {
        ref.change(settingOfLook(title!), look.encode());
      } else {
        ref
          ..change(Settings.readerLayout, look.layout)
          ..change(Settings.readerDirection, look.direction);
      }
    }

    final paged = look.isPaged;
    final flowing = look.layout == ReaderLayout.flowing;
    final phone = Platform.isAndroid || Platform.isIOS;
    return Column(
      children: [
        SettingsSection('Layout', [
          PictureChoice(
            options: ReaderLayout.values,
            value: look.layout,
            label: (layout) => layout.label,
            description: (layout) => layout.description,
            picture: (layout, color) => LayoutPicture(layout, color: color),
            onChanged: (layout) => change(
              look.having(
                layout: layout,
                // A strip that goes sideways is rarely what somebody wants.
                direction: layout == ReaderLayout.strip && layout != look.layout
                    ? ReaderDirection.down
                    : null,
              ),
            ),
          ),
        ]),
        SettingsSection('Direction', [
          PictureChoice(
            options: ReaderDirection.values,
            value: look.direction,
            label: (direction) => direction.label,
            description: (direction) => direction.description,
            picture: (direction, color) => Icon(
              switch (direction) {
                ReaderDirection.rightToLeft => Icons.arrow_back_rounded,
                ReaderDirection.leftToRight => Icons.arrow_forward_rounded,
                ReaderDirection.down => Icons.arrow_downward_rounded,
                ReaderDirection.up => Icons.arrow_upward_rounded,
              },
              size: 30,
              color: color,
            ),
            onChanged: (direction) => change(look.having(direction: direction)),
          ),
        ]),
        SettingsSection(null, [
          if (title != null)
            SwitchListTile(
              title: const Text('Only for this title'),
              subtitle: Text(
                own != null
                    ? 'The others open as they did'
                    : webtoon
                    ? 'It is a webtoon, so it opens as a long strip'
                    : 'Keeps this layout and direction for it',
              ),
              value: own != null,
              onChanged: (on) =>
                  ref.change(settingOfLook(title), on ? look.encode() : ''),
            ),
          const ToggleRow(
            Settings.detectWebtoons,
            'Recognise webtoons',
            subtitle: 'What is not from Japan opens as a long strip',
          ),
        ]),
        if (paged) ...[
          SettingsSection('Two pages', [
            PictureChoice(
              options: TwoPages.values,
              value: ref.setting(Settings.twoPages),
              label: (wish) => wish.label,
              description: (wish) => wish.description,
              picture: (wish, color) => Icon(
                switch (wish) {
                  TwoPages.never => Icons.crop_portrait_rounded,
                  TwoPages.automatic => Icons.screen_rotation_rounded,
                  TwoPages.always => Icons.menu_book_rounded,
                },
                size: 30,
                color: color,
              ),
              onChanged: (wish) => ref.change(Settings.twoPages, wish),
            ),
            if (ref.setting(Settings.twoPages) != TwoPages.never)
              const ToggleRow(
                Settings.coverAlone,
                'First page by itself',
                subtitle: 'So that drawings across two pages fit together',
              ),
          ]),
        ] else
          SettingsSection('Between the pages', [
            if (look.isStrip && look.direction.axis == Axis.vertical)
              PillRow(
                Settings.stripWidth,
                'Width on large screens',
                <double, String>{600: 'Narrow', 820: 'Normal', 1100: 'Wide'},
                width: 76,
              ),
            PillRow(
              flowing ? Settings.flowingGap : Settings.stripGap,
              'Space between pages',
              <double, String>{0: 'None', 6: 'Thin', 12: 'Small', 32: 'Large'},
              width: 66,
            ),
            if (flowing)
              const ToggleRow(
                Settings.closeUp,
                'Close up small pages',
                subtitle: 'Otherwise each has the screen to itself',
              ),
          ]),
        if (!look.isStrip)
          SettingsSection('Turning pages', [
            const ToggleRow(
              Settings.tapToTurn,
              'Tap the sides',
              subtitle: 'The middle shows the controls',
            ),
            if (ref.setting(Settings.tapToTurn))
              const ToggleRow(Settings.swapTaps, 'Swap the two sides'),
            if (paged && look.direction.axis == Axis.horizontal)
              PillRow(Settings.pageTurn, 'Pages turn like', {
                PageTurn.slide: 'Slides',
                PageTurn.book: 'A book',
              }, width: 76),
            if (paged)
              const ToggleRow(Settings.animateTurns, 'Move pages when tapping'),
          ]),
        SettingsSection('Auto scroll', [
          if (!paged)
            PillRow(
              Settings.scrollSpeed,
              'Speed',
              const {
                25: 'Slow',
                60: 'Normal',
                115: 'Fast',
                200: 'Faster',
              }.map((k, v) => MapEntry(k.toDouble(), v)),
              width: 68,
            )
          else
            PillRow(Settings.turnEvery, 'Seconds for a page', {
              for (final seconds in const [5.0, 10.0, 20.0, 30.0])
                seconds: plainNumber(seconds),
            }, width: 52),
        ], note: 'Start it with the button at the top of the reader.'),
        SettingsSection('Pages', [
          if (paged) ...[
            PillRow(Settings.pageFit, 'Size', {
              for (final fit in PageFit.values) fit: fit.label,
            }, width: 96),
            const ToggleRow(
              Settings.doubleTapZoom,
              'Double tap the middle to zoom',
            ),
            const ToggleRow(
              Settings.turnWide,
              'Turn wide pages',
              subtitle: 'Puts them on their side, so that they fill the screen',
            ),
          ],
          const ToggleRow(
            Settings.cropBorders,
            'Cut off empty borders',
            subtitle: 'Makes the drawings larger',
          ),
          PillRow(Settings.loadAhead, 'Load ahead', {
            for (final count in Settings.loadAhead.options)
              count: plainNumber(count),
          }, width: 48),
          PillRow(Settings.holdPage, 'Holding a page', {
            for (final wish in HoldPage.values) wish: wish.label,
          }, width: 76),
        ], note: 'A page that is open can be saved as a picture too.'),
        SettingsSection('Screen', [
          PillRow(Settings.paper, 'Around the pages', {
            for (final paper in Paper.values) paper: paper.label,
          }, width: 68),
          if (phone)
            PillRow(Settings.rotation, 'Rotation', {
              for (final way in ScreenRotation.values) way: way.label,
            }, width: 80),
          if (phone)
            const ToggleRow(
              Settings.fullScreen,
              'Full screen',
              subtitle: 'Hides the clock together with the controls',
            ),
          const ToggleRow(Settings.keepAwake, 'Keep the screen on'),
          const ToggleRow(Settings.pageNumber, 'Show the page number'),
          PillRow(Settings.pageSlider, 'Slider for the pages', {
            for (final place in PageSlider.values) place: place.label,
          }, width: 86),
          const ToggleRow(
            Settings.sourceName,
            'Show the extension',
            subtitle: 'Next to the name of the chapter',
          ),
          const ToggleRow(
            Settings.hideBars,
            'Begin without controls',
            subtitle: 'Tap the middle to bring them back',
          ),
          const ToggleRow(
            Settings.tapHint,
            'Show the tap areas',
            subtitle: 'For a moment when a chapter opens',
          ),
        ]),
        const SettingsSection('Your progress', [
          PercentRow(Settings.readAt, 'A chapter is read after'),
        ], note: 'Below 100% when chapters end with pages that are no story.'),
        SettingsSection('Going to the next chapter', [
          const ToggleRow(
            Settings.continuous,
            'Read on without a break',
            subtitle: 'The chapters before and after follow by themselves',
          ),
          if (!ref.setting(Settings.continuous))
            const ToggleRow(
              Settings.pullForNext,
              'Pull past the end',
              subtitle: 'Past the beginning for the one before',
            ),
          const ToggleRow(Settings.skipFinished, 'Skip chapters you finished'),
          const ToggleRow(
            Settings.skipDuplicates,
            'Skip duplicates',
            subtitle: 'Other versions of the same chapter',
          ),
        ]),
        if (Platform.isAndroid)
          SettingsSection('Volume keys', [
            const ToggleRow(Settings.volumeKeys, 'Turn pages with them'),
            if (ref.setting(Settings.volumeKeys))
              const ToggleRow(Settings.swapVolumeKeys, 'Swap up and down'),
          ]),
      ],
    );
  }
}

/// Shows on a small screen how pages follow each other.
class LayoutPicture extends StatelessWidget {
  const LayoutPicture(this.layout, {super.key, required this.color});

  final ReaderLayout layout;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(32, 40),
    painter: _LayoutPainter(layout, color),
  );
}

class _LayoutPainter extends CustomPainter {
  const _LayoutPainter(this.layout, this.color);

  final ReaderLayout layout;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(7),
    ).deflate(1);
    canvas.drawRRect(
      screen,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.clipRRect(screen.deflate(3));
    final page = Paint()..color = color.withValues(alpha: .75);
    void draw(double top, double bottom, {double side = 6}) => canvas.drawRRect(
      RRect.fromLTRBR(
        side,
        top,
        size.width - side,
        bottom,
        const Radius.circular(2),
      ),
      page,
    );
    switch (layout) {
      case ReaderLayout.paged:
        draw(7, 33);
      case ReaderLayout.flowing:
        draw(-10, 9);
        draw(12, 29);
        draw(32, 50);
      case ReaderLayout.strip:
        canvas.saveLayer(Offset.zero & size, Paint());
        draw(0, size.height, side: 4);
        // Drawings that follow each other without a border.
        final line = Paint()
          ..blendMode = BlendMode.clear
          ..strokeWidth = 1.5;
        for (final (left, right) in const [(14.0, 9.0), (22.0, 28.0)]) {
          canvas.drawLine(Offset(0, left), Offset(size.width, right), line);
        }
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LayoutPainter old) =>
      old.layout != layout || old.color != color;
}
