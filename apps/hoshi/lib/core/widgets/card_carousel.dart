import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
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

  final int count;

  /// `drift` says how far the card is from its resting place, from -1 to 1.
  final Widget Function(int index, double drift) itemBuilder;
  final ValueChanged<int>? onFocused;

  @override
  State<CardCarousel> createState() => _CardCarouselState();
}

class _CardCarouselState extends State<CardCarousel> {
  static const _height = 208.0;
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
    height: _height,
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
    final fonts = Theme.of(context).textTheme;
    final banner = this.banner;
    final drift = CardStyle.of(context).drift ? this.drift : 0.0;
    return Pressable(
      onTap: onTap,
      label: label,
      radius: 30,
      child: ClipRRect(
        borderRadius: context.corner(30),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF14171E)),
            if (banner == null)
              CoverWash(cover: cover)
            else
              Image(
                image: remoteImageProvider(banner),
                fit: BoxFit.cover,
                // Moves slower than the card, as if it were further away.
                alignment: Alignment(-drift, 0),
                errorBuilder: (_, _, _) => CoverWash(cover: cover),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xE60B0D12), Color(0x660B0D12)],
                ),
              ),
            ),
            Positioned(
              right: 18,
              top: 16,
              bottom: 16,
              child: Transform.translate(
                offset: Offset(drift * 46, 0),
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
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: fonts.headlineSmall?.copyWith(
                      fontSize: 22,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fonts.bodyMedium?.copyWith(color: mutedText),
                  ),
                  const Spacer(),
                  footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
