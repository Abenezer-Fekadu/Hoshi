import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../preferences/preferences.dart';
import 'card_carousel.dart' show inkGrey;
import 'cover_flight.dart';
import 'motion.dart';
import 'part_bar.dart';
import 'remote_image.dart';
import 'ticket_border.dart';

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

  Widget _tile(BuildContext context) => Pressable(
    onTap: onTap,
    onLongPress: onLongPress,
    label: [flight.title, ?badge, if (isFavourite) 'favourite'].join(', '),
    radius: 20,
    child: _styled(context, CardStyle.of(context)),
  );

  Widget _styled(BuildContext context, CardStyle style) {
    final colors = Theme.of(context).colorScheme;
    final rounded = RoundedRectangleBorder(borderRadius: context.corner(20));
    switch (style.poster) {
      case PosterStyle.bare || PosterStyle.over || PosterStyle.glass:
        return _Edge(style, shape: rounded, child: _cover(context, style));
      case PosterStyle.below || PosterStyle.ink:
        final ink = style.poster == PosterStyle.ink;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Edge(
              style,
              shape: rounded,
              line: ink
                  ? BorderSide(color: colors.onSurface, width: 2.5)
                  : null,
              shadow: ink ? PosterShadow.accent : null,
              child: _cover(context, style),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: _title(
                  context,
                  style.titles.align,
                  weight: ink ? FontWeight.w800 : null,
                  color: ink ? colors.onSurface : null,
                ),
              ),
            ),
          ],
        );
      case PosterStyle.framed:
        return _Edge(
          style,
          shape: rounded,
          line: BorderSide(color: colors.outlineVariant),
          color: colors.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: _onCard(context, style, radius: 15, indent: 5),
          ),
        );
      case PosterStyle.ticket:
        return _Edge(
          style,
          shape: TicketBorder(
            radius: context.corner(16),
            stub: titleTileLabel(context),
          ),
          color: colors.primaryContainer,
          child: CustomPaint(
            foregroundPainter: _Perforation(
              titleTileLabel(context),
              colors.onPrimaryContainer.withValues(alpha: .7),
            ),
            child: _onCard(context, style, color: colors.onPrimaryContainer),
          ),
        );
      case PosterStyle.manga:
        return _Edge(
          style,
          shape: rounded,
          line: BorderSide(color: colors.onSurface, width: 2.5),
          color: Colors.black,
          child: CustomPaint(
            foregroundPainter: _Slant(titleTileLabel(context), colors.primary),
            child: _onCard(context, style, color: Colors.white),
          ),
        );
      case PosterStyle.photo:
        return Transform.rotate(
          // The same way each time it is seen.
          angle: flight.title.hashCode.isEven ? .022 : -.018,
          child: _Edge(
            style,
            shape: RoundedRectangleBorder(borderRadius: context.corner(6)),
            shadow: PosterShadow.soft,
            color: const Color(0xFFF8F5EE),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _cover(context, style, radius: 3),
                  Expanded(
                    child: Center(
                      child: _title(
                        context,
                        TextAlign.center,
                        color: const Color(0xFF2B2722),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case PosterStyle.spine:
        return _Edge(
          style,
          shape: RoundedRectangleBorder(borderRadius: context.corner(10)),
          child: AspectRatio(
            aspectRatio: 1 / style.shape.height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: MediaQuery.textScalerOf(context).scale(24),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    // Where the cover bends.
                    border: const BorderDirectional(
                      end: BorderSide(color: Color(0x40000000), width: 3),
                    ),
                  ),
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: Center(
                      child: _title(
                        context,
                        TextAlign.center,
                        lines: 1,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(child: _cover(context, style, radius: 0)),
              ],
            ),
          ),
        );
    }
  }

  /// The cover with [radius], and the title in the middle of the strip below
  /// it.
  Widget _onCard(
    BuildContext context,
    CardStyle style, {
    double radius = 0,
    double indent = 12,
    Color? color,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _cover(context, style, radius: radius),
      Expanded(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: indent),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: double.infinity,
              child: _title(context, style.titles.align, color: color),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _title(
    BuildContext context,
    TextAlign align, {
    int lines = 2,
    Color? color,
    FontWeight? weight,
    double? height,
  }) => Text(
    flight.title,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: color, fontWeight: weight, height: height),
  );

  /// The picture, with what is on it.
  Widget _cover(BuildContext context, CardStyle style, {double radius = 20}) {
    final over = style.poster == PosterStyle.over;
    final glass = style.poster == PosterStyle.glass;
    final hasBadge = badge != null && style.badges;
    final hasHeart = isFavourite && style.hearts;
    final onTop = style.badgePlace == BadgePlace.top;
    final plain = style.badgeLook == BadgeLook.plain;
    final mark = !hasBadge && !hasHeart
        ? null
        : Transform.translate(
            // Closer to the corner than the text and the bar.
            offset: const Offset(-2, 0),
            child: _Badge(
              hasBadge ? badgeText ?? TextSpan(text: badge) : null,
              heart: hasHeart,
              plain: plain,
            ),
          );
    final bar = progress == null || !style.bars
        ? null
        : PartBar(
            done: progress!,
            soFar: soFar,
            soFarColor: const Color(0xD9FFFFFF),
            background: const Color(0xA60B0D12),
          );
    Widget shade(Alignment from, Alignment to, double start, Color dark) =>
        Positioned.fill(
          child: ClipRRect(
            borderRadius: context.corner(radius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: from,
                  end: to,
                  stops: [start, 1],
                  colors: [const Color(0x000B0D12), dark],
                ),
              ),
            ),
          ),
        );
    final edge = glass ? 6.0 : 10.0;
    final manga = style.poster == PosterStyle.manga;
    final picture = CoverImage(
      cover: flight.cover,
      title: flight.title,
      heroTag: flight.tag,
      shape: 1 / style.shape.height,
      radius: radius,
    );
    return Stack(
      // Beside a spine it is told its size.
      fit: StackFit.passthrough,
      children: [
        manga ? ColorFiltered(colorFilter: inkGrey, child: picture) : picture,
        if (over)
          shade(
            Alignment.topCenter,
            Alignment.bottomCenter,
            .4,
            const Color(0xF20B0D12),
          ),
        // Words without anything behind them have to be read on any picture.
        if (plain && mark != null && (onTop || !over))
          shade(
            onTop ? Alignment.bottomCenter : Alignment.topCenter,
            onTop ? Alignment.topCenter : Alignment.bottomCenter,
            .6,
            const Color(0xB30B0D12),
          ),
        if (onTop && mark != null)
          PositionedDirectional(
            top: 10,
            start: 10,
            // Beside the button, where there is one.
            end: corner == null ? 10 : 48,
            child: Align(alignment: AlignmentDirectional.topStart, child: mark),
          ),
        Positioned(
          left: edge,
          right: edge,
          bottom: manga ? _Slant.rise + 8 : edge,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (!onTop && mark != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: EdgeInsets.only(left: glass ? 4 : 0),
                    child: mark,
                  ),
                ),
              if (glass)
                // Clear and not blurred, as there can be dozens on a page.
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xB80B0D12),
                    borderRadius: context.corner(15),
                    border: Border.all(color: const Color(0x40FFFFFF)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 7,
                    children: [
                      _title(
                        context,
                        style.titles.align,
                        color: Colors.white,
                        height: 1.2,
                      ),
                      ?bar,
                    ],
                  ),
                )
              else ...[
                if (over)
                  _title(
                    context,
                    style.titles.align,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ?bar,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// What a poster is cut out of: its shape, a line around it and a shadow
/// under it.
class _Edge extends StatelessWidget {
  const _Edge(
    this.style, {
    required this.shape,
    required this.child,
    this.line,
    this.shadow,
    this.color,
  });

  final CardStyle style;
  final OutlinedBorder shape;

  /// What this style has while the person has chosen none.
  final BorderSide? line;
  final PosterShadow? shadow;

  /// Of the card. Without one the child is as good as the whole of it.
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shadow = switch (style.shadow == PosterShadow.none
        ? this.shadow ?? PosterShadow.none
        : style.shadow) {
      PosterShadow.none => null,
      PosterShadow.soft => const BoxShadow(
        color: Color(0x66000000),
        blurRadius: 14,
        offset: Offset(0, 6),
      ),
      PosterShadow.accent => BoxShadow(
        color: colors.primary,
        offset: const Offset(4, 4),
      ),
    };
    final line = switch (style.outline) {
      PosterOutline.none => this.line ?? BorderSide.none,
      PosterOutline.thin => BorderSide(color: colors.outline),
      PosterOutline.accent => BorderSide(color: colors.primary, width: 2.5),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        color: color,
        shadows: [?shadow],
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(shape: shape.copyWith(side: line)),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: child,
        ),
      ),
    );
  }
}

/// The foot of a page of manga: black with dots, below a line at a slant. The
/// title is painted under it, so it keeps clear of the strip with that.
class _Slant extends CustomPainter {
  const _Slant(this.strip, this.accent);

  /// How far it reaches into the picture, on the right.
  static const rise = 26.0;

  final double strip;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = size.height - strip;
    final left = Offset(0, foot + 2);
    final right = Offset(size.width, foot - rise);
    canvas.drawPath(
      Path()..addPolygon([left, right, Offset(size.width, foot + 2)], true),
      Paint()..color = Colors.black,
    );
    final dots = Paint()..color = const Color(0x40FFFFFF);
    const step = 6.0;
    for (var x = step; x < size.width; x += step) {
      final edge = left.dy + (right.dy - left.dy) * x / size.width;
      for (var y = 1; y < 5; y++) {
        final at = edge + 1 + y * step + ((x ~/ step).isOdd ? step / 2 : 0);
        // Smaller the further they are from the picture.
        if (at < foot + 4) {
          canvas.drawCircle(Offset(x, at), 2.2 - y * .35, dots);
        }
      }
    }
    for (final (color, width, shift) in [
      (accent, 5.0, 3.0),
      (Colors.white, 2.5, 0.0),
    ]) {
      canvas.drawLine(
        left.translate(0, shift),
        right.translate(0, shift),
        Paint()
          ..color = color
          ..strokeWidth = width,
      );
    }
  }

  @override
  bool shouldRepaint(_Slant old) => old.strip != strip || old.accent != accent;
}

/// The dots along which a ticket is torn.
class _Perforation extends CustomPainter {
  const _Perforation(this.stub, this.color);

  final double stub;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 13.0; x < size.width - 11; x += 7) {
      canvas.drawCircle(Offset(x, size.height - stub + 4), 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation old) =>
      old.stub != stub || old.color != color;
}

/// Words on a cover, after a heart if the title is a favourite.
class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.heart, required this.plain});

  /// Keep words readable on any picture.
  static const _shadows = [
    Shadow(color: Color(0xE6000000), blurRadius: 3),
    Shadow(color: Color(0xB3000000), blurRadius: 10),
  ];

  final TextSpan? text;
  final bool heart;

  /// Without anything behind it.
  final bool plain;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: plain ? null : const Color(0xD90B0D12),
      borderRadius: context.corner(12),
    ),
    child: Padding(
      padding: plain
          ? const EdgeInsets.symmetric(horizontal: 2)
          : EdgeInsets.symmetric(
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
                shadows: plain ? _shadows : null,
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
                  shadows: plain ? _shadows : null,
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
            mainAxisExtent:
                tileWidth * CardStyle.of(context).shape.height +
                titleTileLabel(context),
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
            AspectRatio(
              aspectRatio: 1 / CardStyle.of(context).shape.height,
              child: const Skeleton(),
            ),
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
      height:
          width * CardStyle.of(context).shape.height + titleTileLabel(context),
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
