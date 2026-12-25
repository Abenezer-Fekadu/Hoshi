import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/widgets/motion.dart';
import 'cast_controller.dart';
import 'tv_sheet.dart';

/// What plays on the TV, floating over the dock. Leads to the remote.
class TvBar extends ConsumerWidget {
  const TvBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cast = ref.watch(castProvider);
    final CastState(:tv, :key, :details, :unit) = cast;
    if (tv == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final words = Theme.of(context).textTheme;
    final controller = ref.read(castProvider.notifier);
    return Entrance(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Pressable(
          label: unit == null
              ? 'Linked to ${tv.name}'
              : '${details!.entry.title}, ${unit.title}, on ${tv.name}',
          radius: 22,
          onTap: () => unit == null
              ? showTvSheet(context)
              : context.push(Routes.unit(key!, unit.id)),
          child: Material(
            color: colors.inverseSurface,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  child: Row(
                    spacing: 12,
                    children: [
                      Icon(
                        Icons.cast_connected_rounded,
                        size: 20,
                        color: colors.inversePrimary,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              unit == null
                                  ? tv.name
                                  : '${details!.entry.title}, ${unit.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: words.labelLarge?.copyWith(
                                color: colors.onInverseSurface,
                              ),
                            ),
                            Text(
                              unit == null
                                  ? 'Open an episode to play it there'
                                  : cast.problem ?? 'On ${tv.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: words.bodySmall?.copyWith(
                                color: colors.onInverseSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (unit == null)
                        IconButton(
                          tooltip: 'Disconnect',
                          color: colors.onInverseSurface,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: controller.unlink,
                        )
                      else
                        IconButton(
                          tooltip: cast.isPlaying ? 'Pause' : 'Play',
                          color: colors.onInverseSurface,
                          icon: cast.isBusy
                              ? SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: colors.onInverseSurface,
                                  ),
                                )
                              : Icon(
                                  cast.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                          onPressed: cast.isBusy ? null : controller.toggle,
                        ),
                    ],
                  ),
                ),
                if (cast.duration > Duration.zero)
                  LinearProgressIndicator(
                    minHeight: 3,
                    value: (cast.position.inSeconds / cast.duration.inSeconds)
                        .clamp(0, 1),
                    color: colors.inversePrimary,
                    backgroundColor: Colors.transparent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
