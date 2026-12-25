import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
    label: badge == null ? flight.title : '${flight.title}, $badge',
    radius: 20,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            CoverImage(
              cover: flight.cover,
              title: flight.title,
              heroTag: flight.tag,
            ),
            if (badge != null)
              Positioned(
                left: 8,
                right: 8,
                bottom: progress == null ? 8 : 24,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: _Badge(badgeText ?? TextSpan(text: badge)),
                ),
              ),
            if (progress != null)
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: PartBar(
                  done: progress!,
                  soFar: soFar,
                  soFarColor: const Color(0xD9FFFFFF),
                  background: const Color(0xA60B0D12),
                ),
              ),
          ],
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              flight.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final TextSpan text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xD90B0D12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      // Numbers that are cut off would be wrong, so they shrink instead.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          text,
          maxLines: 1,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}

/// Space the label needs at the person's chosen text size.
double _labelHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(TitleTile.labelHeight - 10) + 10;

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
        final gap = width < 600 ? 14.0 : 22.0;
        // Three across on a phone, then as many as fit comfortably.
        final columns = ((width + gap) / ((width < 600 ? 122 : 190) * scale))
            .floor()
            .clamp(2, 12);
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return SliverGrid.builder(
          itemCount: widget.count,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: 14,
            mainAxisExtent: tileWidth * 1.5 + _labelHeight(context),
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
        itemBuilder: (_) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 2 / 3, child: Skeleton()),
            SizedBox(height: 12),
            Skeleton(width: 84, height: 12, radius: 6),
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
      height: width * 1.5 + _labelHeight(context),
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
