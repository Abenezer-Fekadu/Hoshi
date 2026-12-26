import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/stories.dart';
import '../../core/widgets/motion.dart';
import '../accounts/account_avatar.dart';
import 'story_viewer.dart';

/// The people somebody follows who did something lately, each with a ring
/// that fades once it was seen. Nothing when there are none.
class StoryRow extends ConsumerWidget {
  const StoryRow({super.key});

  static const _width = 76.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reels = ref.watch(reelsProvider);
    if (reels.isEmpty) return const SizedBox();
    final seen = readSeen(ref.setting(Settings.seenStories));
    final label = Theme.of(context).textTheme.labelMedium;
    return SizedBox(
      height: 80 + MediaQuery.textScalerOf(context).scale(22),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: gutter - 6),
        itemCount: reels.length,
        itemBuilder: (context, index) {
          final reel = reels[index];
          final fresh = reel.newest > (seen[reel.by.id] ?? 0);
          return Entrance(
            key: ValueKey(reel.by.id),
            index: index < 8 ? index : 0,
            child: Pressable(
              label:
                  'What ${reel.by.name} did'
                  '${fresh ? ', new' : ''}',
              onTap: () => showStories(context, reels, index),
              child: SizedBox(
                width: _width,
                child: Column(
                  children: [
                    StoryRing(
                      fresh: fresh,
                      count: reel.stories.length,
                      child: AccountAvatar(reel.by, size: 56),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reel.by.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: fresh
                          ? label?.copyWith(fontWeight: FontWeight.w700)
                          : label,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One arc for each story, up to a dozen.
class StoryRing extends StatelessWidget {
  const StoryRing({
    super.key,
    required this.fresh,
    required this.count,
    required this.child,
  });

  final bool fresh;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _Ring(
        count.clamp(1, 12),
        fresh ? [colors.primary, colors.tertiary] : [colors.outlineVariant],
      ),
      child: Padding(padding: const EdgeInsets.all(5), child: child),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.count, this.colors);

  final int count;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const turn = 6.283185307179586;
    final area = (Offset.zero & size).deflate(1.5);
    final gap = count == 1 ? 0.0 : .16;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = count == 1 ? StrokeCap.butt : StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colors.first, colors.last],
      ).createShader(area);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(
        area,
        -turn / 4 + turn / count * i + gap / 2,
        turn / count - gap,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.count != count ||
      old.colors.first != colors.first ||
      old.colors.last != colors.last;
}
