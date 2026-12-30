import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/card_style.dart';
import '../../../app/theme.dart';
import '../../../core/haptics.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/sources/source_providers.dart';
import '../../../core/widgets/floating.dart';
import '../../../core/widgets/motion.dart';
import '../../reader/reader_look.dart';
import '../../reader/tap_areas.dart';
import '../settings_widgets.dart';

class ReaderSettingsPage extends StatelessWidget {
  const ReaderSettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const SettingsScaffold(title: 'Reader', children: [ReaderSettings()]);
}

/// The parts of the settings below.
enum ReaderPart {
  pages('Pages'),
  controls('Controls'),
  colors('Colours');

  const ReaderPart(this.label);

  final String label;
}

/// The settings inside the reader, one part at a time and low enough to see
/// what they do to the page behind them.
class ReaderSheet extends StatefulWidget {
  const ReaderSheet({super.key, required this.title, required this.webtoon});

  final TitleKey title;
  final bool webtoon;

  @override
  State<ReaderSheet> createState() => _ReaderSheetState();
}

class _ReaderSheetState extends State<ReaderSheet> {
  /// Where it was left, until the app closes.
  static var _last = ReaderPart.pages;
  var _part = _last;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .56,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 2, gutter, 4),
          child: PillSwitch(
            options: {for (final part in ReaderPart.values) part: part.label},
            optionWidth: 104,
            value: _part,
            onChanged: (part) => setState(() => _last = _part = part),
          ),
        ),
        Flexible(
          child: AnimatedSize(
            duration: Motion.of(context, Motion.standard),
            curve: Motion.settle,
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              // Each begins at its top.
              key: ValueKey(_part),
              padding: const EdgeInsets.only(bottom: 16),
              child: Entrance(
                child: ReaderSettings(
                  title: widget.title,
                  webtoon: widget.webtoon,
                  part: _part,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

ReaderLook _lookOf(
  AppPreferences preferences,
  TitleKey? title, {
  required bool webtoon,
}) =>
    (title == null ? null : ownLook(preferences, title)) ??
    (webtoon ? ReaderLook.webtoon : ReaderLook.of(preferences));

/// How the pages are laid out and which way they go. Also a sheet of its own
/// in the reader.
class LookSettings extends ConsumerWidget {
  const LookSettings({super.key, this.title, this.webtoon = false});

  final TitleKey? title;
  final bool webtoon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = this.title;
    final own =
        title != null &&
        ref.watch(preferencesProvider.select((p) => ownLook(p, title))) != null;
    final look = ref.watch(
      preferencesProvider.select((p) => _lookOf(p, title, webtoon: webtoon)),
    );
    void change(ReaderLook look) {
      if (own || webtoon) {
        ref.change(settingOfLook(title!), look.encode());
      } else {
        ref
          ..change(Settings.readerLayout, look.layout)
          ..change(Settings.readerDirection, look.direction);
      }
    }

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
                own
                    ? 'The others open as they did'
                    : webtoon
                    ? 'It is a webtoon, so it opens as a long strip'
                    : 'Keeps this layout and direction for it',
              ),
              value: own,
              onChanged: (on) =>
                  ref.change(settingOfLook(title), on ? look.encode() : ''),
            ),
          const ToggleRow(
            Settings.detectWebtoons,
            'Recognise webtoons',
            subtitle: 'What is not from Japan opens as a long strip',
          ),
        ]),
      ],
    );
  }
}

/// Also opened from inside the reader, see [ReaderSheet].
class ReaderSettings extends ConsumerWidget {
  const ReaderSettings({
    super.key,
    this.title,
    this.webtoon = false,
    this.part,
  });

  /// The only part to show, or null for all of them.
  final ReaderPart? part;

  /// What is being read, so that it can be different from the others.
  final TitleKey? title;

  /// Whether [title] opens as a long strip because it is a webtoon.
  final bool webtoon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = this.title;
    final look = ref.watch(
      preferencesProvider.select((p) => _lookOf(p, title, webtoon: webtoon)),
    );
    final paged = look.isPaged;
    final flowing = look.layout == ReaderLayout.flowing;
    final phone = Platform.isAndroid || Platform.isIOS;
    final taps = tapsTurn(look, ref.watch(preferencesProvider));
    return Column(
      children: [
        if (part == null || part == ReaderPart.pages) ...[
          LookSettings(title: title, webtoon: webtoon),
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
              if (look.isStrip && look.direction.axis == Axis.vertical) ...[
                const PercentRow(Settings.stripMargins, 'Free at the sides'),
                PillRow(
                  Settings.stripWidth,
                  'Width on large screens',
                  <double, String>{600: 'Narrow', 820: 'Normal', 1100: 'Wide'},
                  width: 76,
                ),
              ],
              PillRow(
                flowing ? Settings.flowingGap : Settings.stripGap,
                'Space between pages',
                <double, String>{
                  0: 'None',
                  6: 'Thin',
                  12: 'Small',
                  32: 'Large',
                },
                width: 66,
              ),
              if (flowing)
                const ToggleRow(
                  Settings.closeUp,
                  'Close up small pages',
                  subtitle: 'Otherwise each has the screen to itself',
                ),
            ]),
          SettingsSection('Size', [
            if (paged)
              PillRow(Settings.pageFit, 'Size', {
                for (final fit in PageFit.values) fit: fit.label,
              }, width: 96),
            const ToggleRow(
              Settings.doubleTapZoom,
              'Double tap the middle to zoom',
            ),
            if (!paged)
              const ToggleRow(
                Settings.zoomOut,
                'Zoom out as well',
                subtitle: 'Shows several pages at once',
              ),
            const ToggleRow(
              Settings.cropBorders,
              'Cut off empty borders',
              subtitle: 'Makes the drawings larger',
            ),
            if (paged)
              const ToggleRow(
                Settings.turnWide,
                'Turn wide pages',
                subtitle:
                    'Puts them on their side, so that they fill the screen',
              ),
            if (look.isStrip)
              PillRow(Settings.splitWide, 'Cut wide pages in two', {
                for (final wish in SplitWide.values) wish: wish.label,
              }, width: 92),
          ], note: 'Two fingers make the pages larger or smaller at any time.'),
          const SettingsSection(
            'Your progress',
            [PercentRow(Settings.readAt, 'A chapter is read after')],
            note: 'Below 100% when chapters end with pages that are no story.',
          ),
          SettingsSection('Going to the next chapter', [
            PillRow(Settings.loadAhead, 'Pages to load ahead', {
              for (final count in Settings.loadAhead.options)
                count: plainNumber(count),
            }, width: 48),
            const ToggleRow(
              Settings.continuous,
              'Read on without a break',
              subtitle: 'The chapters before and after follow by themselves',
            ),
            if (ref.setting(Settings.continuous))
              const ToggleRow(
                Settings.chapterCards,
                'Card between chapters',
                subtitle:
                    'Without it one begins right after the other, unless a '
                    'chapter is missing',
              ),
            if (!ref.setting(Settings.continuous))
              const ToggleRow(
                Settings.pullForNext,
                'Pull past the end',
                subtitle: 'Past the beginning for the one before',
              ),
            const ToggleRow(
              Settings.skipFinished,
              'Skip chapters you finished',
            ),
            const ToggleRow(
              Settings.skipDuplicates,
              'Skip duplicates',
              subtitle: 'Other versions of the same chapter',
            ),
          ]),
        ],
        if (part == null || part == ReaderPart.controls) ...[
          SettingsSection('Taps', [
            if (look.isStrip)
              const ToggleRow(
                Settings.stripTaps,
                'Tap to move on',
                subtitle:
                    'By most of a screen. Otherwise a tap shows the '
                    'controls',
              )
            else
              const ToggleRow(
                Settings.tapToTurn,
                'Tap to turn pages',
                subtitle: 'Otherwise a tap shows the controls',
              ),
            if (taps) ...[
              PictureChoice(
                options: TapZones.values,
                value: ref.setting(Settings.tapZones),
                label: (zones) => zones.label,
                description: (zones) => zones.description,
                picture: (zones, color) => _ZonesPicture(
                  zones,
                  color: color,
                  mirrored:
                      ref.setting(Settings.swapTaps) !=
                      (look.direction == ReaderDirection.rightToLeft),
                  flipped: ref.setting(Settings.flipTaps),
                ),
                onChanged: (zones) => ref.change(Settings.tapZones, zones),
              ),
              if (ref.setting(Settings.tapZones) != TapZones.edges)
                const ToggleRow(Settings.swapTaps, 'Swap left and right'),
              if (ref.setting(Settings.tapZones) != TapZones.sides)
                const ToggleRow(Settings.flipTaps, 'Swap top and bottom'),
            ],
            const ToggleRow(
              Settings.tapHint,
              'Show the tap areas',
              subtitle: 'For a moment when a chapter opens',
            ),
            PillRow(Settings.holdPage, 'Holding a page', {
              for (final wish in HoldPage.values) wish: wish.label,
            }, width: 76),
          ], note: 'A page that is open can be saved as a picture too.'),
          if (paged)
            SettingsSection('Turning pages', [
              if (look.direction.axis == Axis.horizontal)
                PillRow(Settings.pageTurn, 'Pages turn like', {
                  PageTurn.slide: 'Slides',
                  PageTurn.book: 'A book',
                }, width: 76),
              const ToggleRow(Settings.animateTurns, 'Move pages when tapping'),
            ]),
          SettingsSection('On the screen', [
            const PercentRow(Settings.barOpacity, 'How solid the controls are'),
            PillRow(Settings.pageSlider, 'Slider for the pages', {
              for (final place in PageSlider.values) place: place.label,
            }, width: 70),
            const ToggleRow(Settings.pageNumber, 'Show the page number'),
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
            if (phone)
              const ToggleRow(
                Settings.aroundCamera,
                'Pages around the camera',
                subtitle: 'Otherwise that edge of the screen stays empty',
              ),
            const ToggleRow(Settings.keepAwake, 'Keep the screen on'),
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
          if (Platform.isAndroid)
            SettingsSection('Volume keys', [
              const ToggleRow(Settings.volumeKeys, 'Turn pages with them'),
              if (ref.setting(Settings.volumeKeys))
                const ToggleRow(Settings.swapVolumeKeys, 'Swap up and down'),
            ]),
        ],
        if (part == null || part == ReaderPart.colors) const _ColorSettings(),
      ],
    );
  }
}

/// What the pages and the screen around them look like.
class _ColorSettings extends ConsumerWidget {
  const _ColorSettings();

  static const _all = <Setting>[
    Settings.pageBrightness,
    Settings.pageTint,
    Settings.tintStrength,
    Settings.grayscale,
    Settings.inverted,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = Theme.of(context).brightness;
    final tint = ref.setting(Settings.pageTint);
    final changed = [
      for (final setting in _all) ref.setting(setting) != setting.fallback,
    ].contains(true);
    return Column(
      children: [
        SettingsSection('Colours', [
          _Swatches(
            'Around the pages',
            Settings.paper,
            label: (paper) => paper.label,
            colors: (paper) => paper == Paper.auto
                ? [Paper.black.color, Paper.white.color]
                : [paper.under(app).color],
          ),
          const PercentRow(Settings.pageBrightness, 'Brightness'),
          _Swatches(
            'Tint',
            Settings.pageTint,
            label: (tint) => tint.label,
            colors: (tint) => [tint.color],
          ),
          if (tint != Tint.none)
            const PercentRow(Settings.tintStrength, 'How strong'),
          const ToggleRow(Settings.grayscale, 'Without colours'),
          const ToggleRow(
            Settings.inverted,
            'Dark pages',
            subtitle: 'White becomes black, and black white',
          ),
        ]),
        if (changed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextButton.icon(
              onPressed: () {
                for (final setting in _all) {
                  ref.change(setting, setting.fallback);
                }
              },
              icon: const Icon(Icons.restart_alt_rounded, size: 20),
              label: const Text('Show the pages as they are'),
            ),
          ),
      ],
    );
  }
}

/// A choice between a few colors.
class _Swatches<T extends Enum> extends ConsumerWidget {
  const _Swatches(
    this.title,
    this.choice, {
    required this.label,
    required this.colors,
  });

  final String title;
  final Choice<T> choice;
  final String Function(T option) label;

  /// One, or two that share the circle.
  final List<Color> Function(T option) colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final value = ref.setting(choice);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(title, style: theme.textTheme.bodyLarge),
          Row(
            children: [
              for (final option in choice.options)
                Expanded(
                  child: Pressable(
                    radius: 16,
                    selected: option == value,
                    onTap: () {
                      Haptics.choose();
                      ref.change(choice, option);
                    },
                    child: Column(
                      spacing: 6,
                      children: [
                        AnimatedContainer(
                          duration: Motion.of(context, Motion.standard),
                          curve: Motion.settle,
                          width: 40,
                          height: 40,
                          padding: EdgeInsets.all(option == value ? 4 : 0),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: option == value
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              width: option == value ? 2.5 : 1,
                            ),
                          ),
                          child: _Circle(colors(option)),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label(option),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: option == value
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle(this.colors);

  final List<Color> colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        colors: [colors.first, colors.first, colors.last, colors.last],
        stops: const [0, .5, .5, 1],
      ),
    ),
    child: const SizedBox.expand(),
  );
}

/// Shows on a small screen what a tap does where.
class _ZonesPicture extends StatelessWidget {
  const _ZonesPicture(
    this.zones, {
    required this.color,
    required this.mirrored,
    required this.flipped,
  });

  final TapZones zones;
  final Color color;
  final bool mirrored;
  final bool flipped;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 42,
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      borderRadius: context.corner(7),
      border: Border.all(color: color, width: 2),
    ),
    child: Column(
      children: [
        for (var row = 0; row < 3; row++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var column = 0; column < 3; column++)
                  Expanded(
                    child: ColoredBox(
                      color: color.withValues(
                        alpha: switch (tapAreaOf(
                          zones,
                          column,
                          row,
                          mirrored: mirrored,
                          flipped: flipped,
                        )) {
                          TapArea.forward => .85,
                          TapArea.back => .35,
                          TapArea.menu => 0,
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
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
