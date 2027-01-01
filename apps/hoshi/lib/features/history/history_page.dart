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
import '../../core/widgets/title_cover.dart';
import 'clear_history.dart';

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  /// Null for both.
  MediaType? _type;

  /// Days that somebody folded away, until the app closes.
  final _closed = <String>{};

  Widget _days(List<HistoryItem> items) {
    final days = <String, List<HistoryItem>>{};
    for (final item in items) {
      (days[formatDay(context, item.progress.updatedAt)] ??= []).add(item);
    }
    final rows = <Object>[
      for (final MapEntry(key: day, value: items) in days.entries) ...[
        day,
        if (!_closed.contains(day)) ...items,
      ],
    ];
    return ListView.builder(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      itemCount: rows.length,
      itemBuilder: (context, index) => switch (rows[index]) {
        final HistoryItem item => Entrance(
          key: ValueKey(item.title.key),
          index: index,
          child: _HistoryRow(item),
        ),
        final String day => SectionTitle(
          key: ValueKey(day),
          day,
          open: !_closed.contains(day),
          onFold: () => setState(
            () =>
                _closed.contains(day) ? _closed.remove(day) : _closed.add(day),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  @override
  Widget build(BuildContext context) => PageColumn(
    child: Column(
      children: [
        PageHeader(
          title: 'History',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              if (ref.watch(historyProvider).value?.isNotEmpty ?? false)
                FloatingIconButton(
                  icon: Icons.delete_sweep_rounded,
                  label: 'Clear history',
                  onTap: () => showClearHistory(context, ref, type: _type),
                ),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PillSwitch<MediaType?>(
              options: const {
                null: 'All',
                MediaType.anime: 'Anime',
                MediaType.manga: 'Manga',
              },
              value: _type,
              onChanged: (type) => setState(() => _type = type),
            ),
          ),
        ),
        Expanded(
          child: AsyncView(
            value: ref
                .watch(historyProvider)
                .whenData(
                  (items) => [
                    for (final item in items)
                      if (_type == null || item.title.type == _type) item,
                  ],
                ),
            data: (items) => items.isEmpty
                ? const MessageView(
                    icon: Icons.history,
                    title: 'Nothing opened yet',
                    message:
                        'Episodes and chapters you open appear here, so you '
                        'can pick up where you stopped.',
                  )
                : _days(items),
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
                  child: TitleCover(
                    of: (
                      key: title.key,
                      name: title.name,
                      catalogId: item.catalogId,
                    ),
                    cover: title.cover,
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
                  onPressed: () async {
                    final library = ref.read(libraryRepositoryProvider);
                    final rows = await library.removeFromHistory(title.key);
                    if (context.mounted) {
                      offerUndo(
                        context,
                        library,
                        '${title.name} removed',
                        rows,
                      );
                    }
                  },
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
