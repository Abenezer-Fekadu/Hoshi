import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import 'gradient_fill.dart';
import 'motion.dart';
import 'remote_image.dart';

/// Large [FeatureCard]s to swipe through. The next one peeks in from the side.
class CardCarousel extends StatefulWidget {
  const CardCarousel({
    super.key,
    required this.count,
    required this.itemBuilder,
    this.onFocused,
  });

  static const height = 208.0;

  final int count;

  /// `drift` says how far the card is from its resting place, from -1 to 1.
  final Widget Function(int index, double drift) itemBuilder;
  final ValueChanged<int>? onFocused;

  @override
  State<CardCarousel> createState() => _CardCarouselState();
}

class _CardCarouselState extends State<CardCarousel> {
  static const _maxWidth = 520.0;

  PageController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// The share of the screen that one card takes.
  PageController _controllerFor(double width) {
    final fraction = widget.count == 1 && width < _maxWidth
        ? 1.0
        : math.min(.9, _maxWidth / width);
    final current = _controller;
    if (current != null && current.viewportFraction == fraction) return current;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return _controller = PageController(viewportFraction: fraction);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: CardCarousel.height,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final controller = _controllerFor(constraints.maxWidth);
        final fillsRow = controller.viewportFraction == 1;
        return PageView.builder(
          key: ValueKey(controller.viewportFraction),
          controller: controller,
          padEnds: false,
          itemCount: widget.count,
          onPageChanged: widget.onFocused,
          itemBuilder: (context, index) => AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final page =
                  controller.hasClients &&
                      controller.position.hasContentDimensions
                  ? controller.page ?? 0
                  : 0;
              return Padding(
                padding: EdgeInsets.only(
                  left: gutter,
                  right: fillsRow ? gutter : 0,
                ),
                child: widget.itemBuilder(
                  index,
                  (index - page).clamp(-1.0, 1.0).toDouble(),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// A card in the colours of a cover, with the cover on one side. Always dark,
/// so the text in it is white.
class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.footer,
    required this.onTap,
    required this.label,
    this.banner,
    this.heroTag,
    this.drift = 0,
  });

  static const text = Colors.white;
  static final mutedText = Colors.white.withValues(alpha: .78);

  final String title;
  final String subtitle;
  final RemoteFile? cover;

  /// A wide picture to use as the background.
  final RemoteFile? banner;
  final Widget footer;
  final VoidCallback onTap;

  /// Read aloud in place of the contents.
  final String label;
  final String? heroTag;
  final double drift;

  @override
  Widget build(BuildContext context) {
    final style = CardStyle.of(context);
    final ink = style.feature == FeatureStyle.ink;
    return Pressable(
      onTap: onTap,
      label: label,
      radius: 30,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: context.corner(30),
          border: ink ? Border.all(color: text, width: 3) : null,
        ),
        child: ClipRRect(
          borderRadius: context.corner(30),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Color(ink ? 0xFF000000 : 0xFF14171E)),
              ...switch (style.feature) {
                FeatureStyle.beside => _beside(context),
                FeatureStyle.scene => _scene(context),
                FeatureStyle.glass => _glass(context),
                FeatureStyle.ink => _ink(context),
              },
            ],
          ),
        ),
      ),
    );
  }

  /// Where the picture stands, so that it moves slower than the card, as if it
  /// were further away.
  double _driftOf(BuildContext context) =>
      CardStyle.of(context).drift ? drift : 0;

  List<Widget> _beside(BuildContext context) => [
    if (wideFile(banner) == null)
      CoverWash(cover: cover)
    else
      _picture(context, CoverWash(cover: cover)),
    const GradientFill(
      LinearGradient(colors: [Color(0xE60B0D12), Color(0x660B0D12)]),
    ),
    Positioned(
      right: 18,
      top: 16,
      bottom: 16,
      child: Transform.translate(
        offset: Offset(_driftOf(context) * 46, 0),
        child: CoverImage(
          cover: cover,
          title: title,
          radius: 18,
          heroTag: heroTag,
        ),
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 156, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [..._words(context), const Spacer(), footer],
      ),
    ),
  ];

  List<Widget> _scene(BuildContext context) => [
    _picture(context, _plain(context)),
    const GradientFill(
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [.15, 1],
        colors: [Color(0x1A0B0D12), Color(0xF20B0D12)],
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._words(context, lines: 1),
          const SizedBox(height: 12),
          footer,
        ],
      ),
    ),
  ];

  List<Widget> _glass(BuildContext context) => [
    _picture(context, _plain(context)),
    Positioned(
      left: 10,
      right: 10,
      bottom: 10,
      // Grows with the text in it.
      height: 82 + MediaQuery.textScalerOf(context).scale(46),
      child: ClipRRect(
        borderRadius: context.corner(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x8C0B0D12),
              borderRadius: context.corner(22),
              border: Border.all(color: text.withValues(alpha: .22)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 14,
                children: [
                  CoverImage(
                    cover: cover,
                    title: title,
                    radius: 12,
                    heroTag: heroTag,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ..._words(context, lines: 1, size: 18),
                        const Spacer(),
                        footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ];

  List<Widget> _ink(BuildContext context) => [
    Positioned.fill(
      child: ClipPath(
        clipper: const _Slanted(),
        child: ColorFiltered(
          colorFilter: inkGrey,
          child: _picture(context, _plain(context), at: const Alignment(.4, 0)),
        ),
      ),
    ),
    Positioned.fill(
      child: CustomPaint(
        painter: _InkLines(Theme.of(context).colorScheme.primary),
      ),
    ),
    LayoutBuilder(
      builder: (context, space) => Padding(
        padding: EdgeInsets.fromLTRB(22, 20, space.maxWidth * .44, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ..._words(context),
            const Spacer(),
            // The line comes closer towards the foot.
            Padding(
              padding: EdgeInsets.only(right: space.maxWidth * .1),
              child: footer,
            ),
          ],
        ),
      ),
    ),
  ];

  List<Widget> _words(BuildContext context, {int lines = 2, double size = 22}) {
    final fonts = Theme.of(context).textTheme;
    return [
      Text(
        title,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: fonts.headlineSmall?.copyWith(fontSize: size, color: text),
      ),
      const SizedBox(height: 4),
      Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: fonts.bodyMedium?.copyWith(color: mutedText),
      ),
    ];
  }

  /// The wide picture, or the cover filling the card.
  Widget _picture(
    BuildContext context,
    Widget without, {
    Alignment at = Alignment.center,
  }) => switch (wideFile(banner) ?? cover) {
    null => without,
    final file => Image(
      image: remoteImageProvider(file),
      fit: BoxFit.cover,
      alignment: Alignment(
        (at.x - _driftOf(context)).clamp(-1.0, 1.0),
        // Faces are in the upper half of a cover.
        wideFile(banner) == null ? -.5 : 0,
      ),
      errorBuilder: (_, _, _) => without,
    ),
  };

  /// Stands in for a picture.
  Widget _plain(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Theme.of(context).colorScheme.primary,
          const Color(0xFF14171E),
        ],
      ),
    ),
  );
}

/// Makes a picture look printed in black and white.
const inkGrey = ColorFilter.matrix([
  // Grey, and with more contrast than it had.
  ...[.3, .84, .11, 0, -20],
  ...[.3, .84, .11, 0, -20],
  ...[.3, .84, .11, 0, -20],
  ...[0, 0, 0, 1, 0],
]);

/// Where the edge of the picture is on a card in ink, from top to bottom.
(double, double) _slant(Size size) => (size.width * .64, size.width * .5);

class _Slanted extends CustomClipper<Path> {
  const _Slanted();

  @override
  Path getClip(Size size) {
    final (top, bottom) = _slant(size);
    return Path()
      ..moveTo(top, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(bottom, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_Slanted old) => false;
}

/// The edge of the panel, and dots as they are printed.
class _InkLines extends CustomPainter {
  const _InkLines(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final (top, bottom) = _slant(size);
    final dots = Paint()..color = const Color(0x33FFFFFF);
    const step = 9.0;
    for (var y = 0; y * step < size.height; y++) {
      final down = y * step / size.height;
      final edge = top + (bottom - top) * down;
      for (var x = 1; x < 9; x++) {
        // Smaller the further they are from the picture.
        canvas.drawCircle(
          Offset(edge - x * step - (y.isOdd ? step / 2 : 0), y * step),
          3.2 - x * .36,
          dots,
        );
      }
    }
    for (final (color, width, shift) in [
      (accent, 7.0, -5.0),
      (FeatureCard.text, 4.0, 0.0),
    ]) {
      canvas.drawLine(
        Offset(top + shift, 0),
        Offset(bottom + shift, size.height),
        Paint()
          ..color = color
          ..strokeWidth = width,
      );
    }
  }

  @override
  bool shouldRepaint(_InkLines old) => old.accent != accent;
}
