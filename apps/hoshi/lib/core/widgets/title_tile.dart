import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../preferences/preferences.dart';
import 'cover_flight.dart';
import 'motion.dart';
import 'part_bar.dart';
import 'remote_image.dart';

/// A cover with the title below, used in every grid and shelf.
class TitleTile extends StatelessWidget {
  const TitleTile({
    super.key,
    required this.flight,
    required this.onTap,
    this.badge,
    this.badgeText,
    this.progress,
    this.soFar = 0,
    this.onLongPress,
    this.corner,
    this.isFavourite = false,
  });

  /// Height added below the cover: a gap and two lines of text.
  static const double labelHeight = 52;

  final CoverFlight flight;
  final VoidCallback onTap;

  /// A few characters in the corner of the cover.
  final String? badge;

  /// Drawn in place of [badge], which is then only read aloud.
  final TextSpan? badgeText;

  /// From 0 to 1, drawn along the bottom of the cover.
  final double? progress;

  /// The part of the bar that could be reached by now, from 0 to 1.
  final double soFar;

  final VoidCallback? onLongPress;

  /// A button of its own in the top right corner.
  final Widget? corner;

  /// Marked with a small heart, where the person wants that.
  final bool isFavourite;

  @override
  Widget build(BuildContext context) => corner == null
      ? _tile(context)
      : Stack(
          fit: StackFit.expand,
          children: [
            _tile(context),
            PositionedDirectional(
              top: 0,
              start: 6,
              end: 6,
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: corner,
              ),
            ),
          ],
        );

  Widget _tile(BuildContext context) {
    final style = CardStyle.of(context);
    final over = style.poster == PosterStyle.over;
    final hasBadge = badge != null && style.badges;
    final hasHeart = isFavourite && style.hearts;
    final colors = Theme.of(context).colorScheme;
    final framed = style.poster == PosterStyle.framed;
    final ink = style.poster == PosterStyle.ink;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      label: [flight.title, ?badge, if (isFavourite) 'favourite'].join(', '),
      radius: 20,
      child: _Frame(
        style.poster,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Ink(
              on: ink,
              child: Stack(
                children: [
                  CoverImage(
                    cover: flight.cover,
                    title: flight.title,
                    heroTag: flight.tag,
                    // The card cuts it at the top.
                    radius: framed ? 0 : 20,
                  ),
                  if (over)
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: context.corner(20),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [.4, 1],
                              colors: [Color(0x000B0D12), Color(0xF20B0D12)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        if (hasBadge || hasHeart)
                          Transform.translate(
                            // Closer to the corner than the text and the bar.
                            offset: const Offset(-2, 0),
                            child: _Badge(
                              hasBadge
                                  ? badgeText ?? TextSpan(text: badge)
                                  : null,
                              heart: hasHeart,
                            ),
                          ),
                        if (over)
                          Text(
                            flight.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: Colors.white, height: 1.2),
                          ),
                        if (progress != null)
                          PartBar(
                            done: progress!,
                            soFar: soFar,
                            soFarColor: const Color(0xD9FFFFFF),
                            background: const Color(0xA60B0D12),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (style.poster.hasLabel)
              Expanded(
                child: Container(
                  // In the middle of its strip, whether one line or two.
                  alignment: framed ? AlignmentDirectional.centerStart : null,
                  padding: framed
                      ? const EdgeInsets.symmetric(horizontal: 10)
                      : EdgeInsets.fromLTRB(4, ink ? 12 : 10, 4, 0),
                  child: Text(
                    flight.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: ink ? FontWeight.w800 : null,
                      color: ink ? colors.onSurface : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The small card around a poster that has one.
class _Frame extends StatelessWidget {
  const _Frame(this.style, {required this.child});

  final PosterStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => style != PosterStyle.framed
      ? child
      : Card(
          shape: RoundedRectangleBorder(
            borderRadius: context.corner(20),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
}

/// Draws around a cover with a pen, and a hard shadow in the accent colour.
class _Ink extends StatelessWidget {
  const _Ink({required this.on, required this.child});

  static const _shadow = 4.0;

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: _shadow, bottom: _shadow),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: context.corner(20),
          boxShadow: [
            BoxShadow(
              color: colors.primary,
              offset: const Offset(_shadow, _shadow),
            ),
          ],
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: context.corner(20),
            border: Border.all(color: colors.onSurface, width: 2.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Words on a cover, after a heart if the title is a favourite.
class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.heart});

  final TextSpan? text;
  final bool heart;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xD90B0D12),
      borderRadius: context.corner(12),
    ),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: text == null ? 6 : 9,
        vertical: text == null ? 6 : 4,
      ),
      // Numbers that are cut off would be wrong, so they shrink instead.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            if (heart)
              Icon(
                Icons.favorite_rounded,
                size: 13,
                // Bright in both modes, because it is on something dark.
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.primary
                    : const Color(0xFFFF8FA3),
              ),
            if (text case final text?)
              Text.rich(
                text,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// How much of a [TitleTile] is below its cover, at the person's text size.
double titleTileLabel(BuildContext context) =>
    !CardStyle.of(context).poster.hasLabel
    ? 0
    : MediaQuery.textScalerOf(context).scale(TitleTile.labelHeight - 10) + 10;

/// A responsive grid of [TitleTile]s, as a sliver.
class TitleGrid extends ConsumerStatefulWidget {
  const TitleGrid({super.key, required this.count, required this.itemBuilder});

  final int count;
  final Widget Function(int index) itemBuilder;

  @override
  ConsumerState<TitleGrid> createState() => _TitleGridState();
}

class _TitleGridState extends ConsumerState<TitleGrid> {
  /// Only the first screenful makes an entrance. Tiles that are scrolled to
  /// should simply be there.
  final _sinceShown = Stopwatch()..start();

  @override
  Widget build(BuildContext context) => SliverPadding(
    // The space above is for tiles growing under the mouse.
    padding: const EdgeInsets.fromLTRB(gutter, 6, gutter, 0),
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final scale = ref.setting(Settings.posterSize).scale;
        final bare = CardStyle.of(context).poster == PosterStyle.bare;
        final gap = bare
            ? (width < 600 ? 8.0 : 14.0)
            : (width < 600 ? 14.0 : 22.0);
        // Three across on a phone, then as many as fit comfortably.
        final fitting = ((width + gap) / ((width < 600 ? 122 : 190) * scale))
            .floor()
            .clamp(2, 12);
        final chosen = ref.setting(Settings.posterColumns).round();
        final columns = chosen == 0 ? fitting : chosen;
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return SliverGrid.builder(
          itemCount: widget.count,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: bare ? gap : 14,
            mainAxisExtent: tileWidth * 1.5 + titleTileLabel(context),
          ),
          itemBuilder: (context, index) {
            final tile = widget.itemBuilder(index);
            return _sinceShown.elapsedMilliseconds < 400
                ? Entrance(index: index, child: tile)
                : tile;
          },
        );
      },
    ),
  );
}

/// The outline of a [TitleGrid] while its titles are on their way.
class TitleGridSkeleton extends StatelessWidget {
  const TitleGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => CustomScrollView(
    physics: const NeverScrollableScrollPhysics(),
    slivers: [
      TitleGrid(
        count: 18,
        itemBuilder: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AspectRatio(aspectRatio: 2 / 3, child: Skeleton()),
            if (CardStyle.of(context).poster.hasLabel) ...const [
              SizedBox(height: 12),
              Skeleton(width: 84, height: 12, radius: 6),
            ],
          ],
        ),
      ),
    ],
  );
}

/// One row of [TitleTile]s that scrolls sideways.
class TitleShelf extends ConsumerWidget {
  const TitleShelf({super.key, required this.count, required this.itemBuilder});

  static const double _tileWidth = 132;

  final int count;
  final Widget Function(int index) itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = _tileWidth * ref.setting(Settings.posterSize).scale;
    return SizedBox(
      height: width * 1.5 + titleTileLabel(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        itemCount: count,
        // Tiles grow a little under the mouse.
        clipBehavior: Clip.none,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) => SizedBox(
          width: width,
          child: Entrance(index: index, child: itemBuilder(index)),
        ),
      ),
    );
  }
}
