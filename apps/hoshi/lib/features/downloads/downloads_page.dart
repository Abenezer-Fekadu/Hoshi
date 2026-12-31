import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/releases/notifications.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../settings/settings_topic.dart';
import 'download_place.dart';
import 'download_queue.dart';

enum _View { queue, kept }

/// What is on its way to this device, and what is there. Works without a
/// connection.
class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  @override
  void initState() {
    super.initState();
    // Whoever looks here knows how they ended.
    ref
        .read(notificationsProvider)
        .clearDownloadsEnded()
        .catchError(
          (Object error) => debugPrint('Could not be taken back: $error'),
        );
  }

  /// The queue while there is one, until the person decides.
  _View? _chosen;

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(downloadsProvider);
    return Scaffold(
      body: PageColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'Downloads',
              back: true,
              trailing: FloatingIconButton(
                icon: Icons.tune_rounded,
                label: 'Download settings',
                onTap: () =>
                    context.push(Routes.openSettings(SettingsTopic.downloads)),
              ),
            ),
            Expanded(
              child: AsyncView(
                value: value,
                data: (items) {
                  bool isKept(DownloadItem item) =>
                      item.row.state == DownloadState.done;
                  final kept = items.where(isKept).toList();
                  final queue = [
                    for (final item in items)
                      if (!isKept(item)) item,
                  ];
                  final view =
                      _chosen ?? (queue.isEmpty ? _View.kept : _View.queue);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          gutter,
                          0,
                          gutter,
                          16,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PillSwitch(
                            optionWidth: 140,
                            options: {
                              _View.queue: queue.isEmpty
                                  ? 'Queue'
                                  : 'Queue (${queue.length})',
                              _View.kept: 'On this device',
                            },
                            value: view,
                            onChanged: (view) => setState(() => _chosen = view),
                          ),
                        ),
                      ),
                      Expanded(
                        child: FadeSwitcher(
                          child: view == _View.queue
                              ? DownloadQueue(queue)
                              : _Kept(kept),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Kept extends StatelessWidget {
  const _Kept(this.items);

  final List<DownloadItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const MessageView(
        icon: Icons.download_rounded,
        title: 'Nothing here yet',
        message:
            'Use the arrow next to an episode or chapter to keep it on this '
            'device.',
      );
    }
    final groups = <TitleKey, List<DownloadItem>>{};
    for (final item in items) {
      (groups[item.title.key] ??= []).add(item);
    }
    return ListView(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
          child: Card(child: DownloadPlaceCard()),
        ),
        for (final (index, group) in groups.values.indexed)
          Entrance(
            key: ValueKey(group.first.title.key),
            index: index < 8 ? index : 0,
            child: _Title(group),
          ),
      ],
    );
  }
}

class _Title extends ConsumerStatefulWidget {
  const _Title(this.items);

  final List<DownloadItem> items;

  @override
  ConsumerState<_Title> createState() => _TitleState();
}

class _TitleState extends ConsumerState<_Title> {
  var _open = false;

  /// Ids of what is about to be deleted. Holding one begins with it.
  final _picked = <String>{};

  Future<void> _delete(List<Download> rows, String what) async {
    final service = ref.read(downloadServiceProvider);
    final size = formatBytes(rows.fold(0, (sum, row) => sum + row.bytes));
    if (!await confirm(
      context,
      title: rows.length == 1
          ? 'Delete this download?'
          : 'Delete these downloads?',
      message: '$what. That frees $size, and your place is kept.',
      action: 'Delete',
      icon: Icons.delete_rounded,
      danger: true,
    )) {
      return;
    }
    if (mounted) setState(_picked.clear);
    await service.remove(rows);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.items.first.title;
    final rows = [for (final item in widget.items) item.row]..sort(byNumber);
    final open = _open;
    final colors = Theme.of(context).colorScheme;
    final unit = title.type == MediaType.manga ? 'chapter' : 'episode';
    final count = '${rows.length} $unit${rows.length == 1 ? '' : 's'}';
    final bytes = rows.fold(0, (sum, row) => sum + row.bytes);
    final picked = [
      for (final row in rows)
        if (_picked.contains(row.unitId)) row,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: AnimatedSize(
          duration: Motion.of(context, Motion.standard),
          curve: Motion.settle,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              InkWell(
                onTap: () => setState(() => _open = !open),
                child: SizedBox(
                  height: 88,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: CoverImage(
                          cover:
                              ref.watch(keptCoverProvider(title.key)).value ??
                              title.cover,
                          title: title.name,
                          radius: 14,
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
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '$count, ${formatBytes(bytes)}',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete all of ${title.name}',
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: colors.onSurfaceVariant,
                        onPressed: () =>
                            _delete(rows, '$count of ${title.name}'),
                      ),
                      AnimatedRotation(
                        turns: open ? .5 : 0,
                        duration: Motion.of(context, Motion.standard),
                        child: const Icon(Icons.expand_more_rounded),
                      ),
                      const SizedBox(width: 14),
                    ],
                  ),
                ),
              ),
              if (open && picked.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => setState(_picked.clear),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _picked.addAll(rows.map((row) => row.unitId)),
                        ),
                        child: const Text('All'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () => _delete(
                          picked,
                          picked.length == 1
                              ? picked.single.unitTitle
                              : '${picked.length} ${unit}s of ${title.name}',
                        ),
                        icon: const Icon(Icons.delete_rounded, size: 20),
                        label: Text('Delete ${picked.length}'),
                      ),
                    ],
                  ),
                ),
              if (open)
                for (final row in rows)
                  _Unit(
                    row,
                    picked: picked.isEmpty
                        ? null
                        : _picked.contains(row.unitId),
                    onPick: () => setState(
                      () => _picked.remove(row.unitId)
                          ? null
                          : _picked.add(row.unitId),
                    ),
                    onDelete: () => _delete([row], row.unitTitle),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Unit extends ConsumerWidget {
  const _Unit(
    this.row, {
    required this.picked,
    required this.onPick,
    required this.onDelete,
  });

  final Download row;

  /// Null while nothing is being picked.
  final bool? picked;
  final VoidCallback onPick;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final picture = ref.watch(unitPictureProvider(row)).value;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 6),
      selected: picked ?? false,
      leading: row.type == MediaType.manga
          ? SizedBox(
              width: 36,
              height: 50,
              child: CoverImage(
                cover: picture,
                title: row.unitTitle,
                radius: 8,
              ),
            )
          : const SizedBox(
              width: 36,
              child: Icon(Icons.play_circle_outline_rounded),
            ),
      title: Text(row.unitTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        formatBytes(row.bytes),
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      trailing: switch (picked) {
        null => IconButton(
          tooltip: 'Delete ${row.unitTitle}',
          icon: const Icon(Icons.delete_outline_rounded),
          color: colors.onSurfaceVariant,
          onPressed: onDelete,
        ),
        final picked => Checkbox(value: picked, onChanged: (_) => onPick()),
      },
      onLongPress: onPick,
      onTap: picked != null
          ? onPick
          : () => context.push(Routes.unit(row.titleKey, row.unitId)),
    );
  }
}
