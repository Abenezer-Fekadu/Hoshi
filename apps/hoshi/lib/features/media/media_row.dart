import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';
import 'list_editor.dart';
import 'media_tile.dart';
import 'release_progress.dart';

/// A catalogue title with what helps to choose between several.
class MediaRow extends ConsumerWidget {
  const MediaRow(this.media, {super.key, required this.from});

  final CatalogMedia media;
  final String from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final entry = ref.watch(
      listEntryProvider((type: media.type, id: media.ids.anilist)),
    );
    final flight = flightOf(ref, media, from);
    final count = media.unitCount;
    final unit = media.type == MediaType.anime ? 'episode' : 'chapter';
    final facts = [
      ?media.format,
      if (media.year != null) '${media.year}',
      if (count != null) '$count $unit${count == 1 ? '' : 's'}',
    ].join(', ');
    final state = [
      if (media.score != null) '${media.score}% liked it',
      if (media.status != AiringStatus.finished) ?media.status?.label,
    ].join(', ');
    final mine = entry == null
        ? null
        : entry.status == ListStatus.completed
        ? entry.status.label(media.type)
        : '${entry.status.label(media.type)}: '
              '${ReleaseProgress(media, entry.progress).description}';
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Pressable(
        radius: 18,
        label: [
          flight.title,
          facts,
          state,
          ?mine,
        ].where((text) => text.isNotEmpty).join(', '),
        onTap: () => context.push(
          Routes.media(media.type, media.ids.anilist),
          extra: flight,
        ),
        onLongPress: () => editListEntry(context, ref, media, flight.title),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              child: CoverImage(
                cover: flight.cover,
                title: flight.title,
                heroTag: flight.tag,
                radius: 16,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    flight.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (facts.isNotEmpty) Text(facts, style: muted),
                  if (state.isNotEmpty) Text(state, style: muted),
                  if (media.genres.isNotEmpty)
                    Text(
                      media.genres.take(3).join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  if (mine != null)
                    Text(
                      mine,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
