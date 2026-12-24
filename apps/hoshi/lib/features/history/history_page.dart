import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageColumn(
    child: Column(
      children: [
        PageHeader(
          title: 'History',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              FloatingIconButton(
                icon: Icons.insights_rounded,
                label: 'Statistics',
                onTap: () => context.push(Routes.statistics),
              ),
              FloatingIconButton(
                icon: Icons.download_rounded,
                label: 'Downloads',
                onTap: () => context.push(Routes.downloads),
              ),
            ],
          ),
        ),
        Expanded(
          child: AsyncView(
            value: ref.watch(historyProvider),
            data: (items) => items.isEmpty
                ? const MessageView(
                    icon: Icons.history,
                    title: 'Nothing opened yet',
                    message:
                        'Episodes and chapters you open appear here, so you '
                        'can pick up where you stopped.',
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      bottom: BottomClearance.of(context),
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final day = formatDay(context, item.progress.updatedAt);
                      final startsDay =
                          index == 0 ||
                          day !=
                              formatDay(
                                context,
                                items[index - 1].progress.updatedAt,
                              );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (startsDay) SectionTitle(day),
                          Entrance(index: index, child: _HistoryRow(item)),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ],
    ),
  );
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow(this.item);

  final HistoryItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HistoryItem(:title, :progress) = item;
    final theme = Theme.of(context);
    final flight = CoverFlight(
      from: 'history',
      id: title.key,
      title: title.name,
      cover: title.cover,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Pressable(
        onTap: () => context.push(
          item.catalogId == null
              ? Routes.title(title.key)
              : Routes.media(title.type, item.catalogId!),
          extra: flight,
        ),
        child: Card(
          child: SizedBox(
            height: 96,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: CoverImage(
                    cover: title.cover,
                    title: title.name,
                    radius: 16,
                    heroTag: flight.tag,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${progress.unitTitle}, '
                        '${progressLabel(title.type, progress)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove from history',
                  icon: const Icon(Icons.close_rounded),
                  color: theme.colorScheme.onSurfaceVariant,
                  onPressed: () => ref
                      .read(libraryRepositoryProvider)
                      .removeFromHistory(title.key),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String progressLabel(MediaType type, UnitProgress progress) {
  if (progress.completed) return 'finished';
  return type == MediaType.manga
      ? 'page ${progress.position} of ${progress.total}'
      : '${formatDuration(Duration(seconds: progress.position))} of '
            '${formatDuration(Duration(seconds: progress.total))}';
}
