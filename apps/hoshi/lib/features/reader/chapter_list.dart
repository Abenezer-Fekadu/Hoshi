import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/sources/open_unit.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/motion.dart';

/// All chapters of what is being read, to go to any of them.
Future<void> showChapterList(
  BuildContext context,
  OpenUnit open, {
  required ValueChanged<MediaUnit> onOpen,
}) => showFloatingSheet<void>(
  context,
  title: 'Chapters',
  subtitle: open.details.entry.title,
  icon: Icons.format_list_bulleted_rounded,
  cover: open.details.entry.cover,
  builder: (context) => ChapterList(
    open,
    onOpen: (unit) {
      Navigator.pop(context);
      if (unit.id != open.unit.id) onOpen(unit);
    },
  ),
);

class ChapterList extends ConsumerStatefulWidget {
  const ChapterList(this.open, {super.key, required this.onOpen});

  final OpenUnit open;
  final ValueChanged<MediaUnit> onOpen;

  @override
  ConsumerState<ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends ConsumerState<ChapterList> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final OpenUnit(:key, :details, :index) = widget.open;
    final units = details.units;
    final progress = ref.watch(progressProvider(key)).value ?? const {};
    final bookmarks = ref.watch(bookmarksProvider(key)).value ?? const {};
    final extent = MediaQuery.textScalerOf(context).scale(62);
    return SizedBox(
      height: min(
        units.length * extent + 16,
        MediaQuery.sizeOf(context).height * .56,
      ),
      child: LayoutBuilder(
        builder: (context, space) {
          // Opens with the one being read in the middle.
          _scroll ??= ScrollController(
            initialScrollOffset: ((index + .5) * extent - space.maxHeight / 2)
                .clamp(0, max(0, units.length * extent + 16 - space.maxHeight)),
          );
          return ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            itemExtent: extent,
            itemCount: units.length,
            itemBuilder: (_, i) => _Chapter(
              units[i],
              reading: i == index,
              progress: progress[units[i].id],
              bookmarked: bookmarks.contains(units[i].id),
              onTap: () => widget.onOpen(units[i]),
            ),
          );
        },
      ),
    );
  }
}

class _Chapter extends StatelessWidget {
  const _Chapter(
    this.unit, {
    required this.reading,
    required this.progress,
    required this.bookmarked,
    required this.onTap,
  });

  final MediaUnit unit;
  final bool reading;
  final UnitProgress? progress;
  final bool bookmarked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final finished = progress?.completed ?? false;
    final date = unit.publishedAt;
    final about = [
      if (reading)
        'You are reading this'
      else if (finished)
        'Finished'
      else if (progress case final progress?)
        'Page ${progress.position} of ${progress.total}',
      if (date != null) formatDay(context, date.toLocal()),
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Pressable(
        radius: 18,
        selected: reading,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: reading ? colors.primaryContainer : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: reading
                              ? colors.onPrimaryContainer
                              : finished
                              ? colors.onSurfaceVariant
                              : null,
                        ),
                      ),
                      if (about.isNotEmpty)
                        Text(
                          about,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: reading
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bookmarked)
                  Icon(
                    Icons.bookmark_rounded,
                    size: 20,
                    color: colors.primary,
                    semanticLabel: 'Bookmarked',
                  ),
                if (finished)
                  Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
