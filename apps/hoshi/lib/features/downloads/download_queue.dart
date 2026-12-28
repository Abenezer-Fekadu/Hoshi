import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';
import 'download_button.dart';

/// Everything on its way, in order, and how far each is.
class DownloadQueue extends ConsumerWidget {
  const DownloadQueue(this.items, {super.key});

  final List<DownloadItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return const MessageView(
        icon: Icons.done_all_rounded,
        title: 'The queue is empty',
        message: 'What you download shows its progress here.',
      );
    }
    // Those that need somebody come last, so that the rest moves up.
    int place(DownloadItem item) => switch (item.row.state) {
      DownloadState.running => 0,
      DownloadState.waiting => 1,
      DownloadState.paused || DownloadState.failed || DownloadState.done => 2,
    };
    final ordered = [
      for (var at = 0; at < 3; at++)
        for (final item in items)
          if (place(item) == at) item,
    ];
    return ListView(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      children: [
        _Summary(items),
        const SizedBox(height: 10),
        for (final (index, item) in ordered.indexed)
          Entrance(
            key: ValueKey((item.row.titleKey, item.row.unitId)),
            index: index < 8 ? index + 1 : 0,
            child: _Item(item, isNext: index == 0),
          ),
      ],
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary(this.items);

  final List<DownloadItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final service = ref.watch(downloadServiceProvider);
    int count(DownloadState state) =>
        items.where((item) => item.row.state == state).length;
    final (running, waiting, paused, failed) = (
      count(DownloadState.running),
      count(DownloadState.waiting),
      count(DownloadState.paused),
      count(DownloadState.failed),
    );
    final going = running + waiting > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: service.held,
                  builder: (_, held, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        held
                            ? 'Waiting for Wi-Fi'
                            : going
                            ? 'Downloading'
                            : 'Paused',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        [
                          if (running > 0) '$running now',
                          if (waiting > 0) '$waiting waiting',
                          if (paused > 0) '$paused paused',
                          if (failed > 0) '$failed failed',
                        ].join(', '),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: going ? service.pauseAll : service.resumeAll,
                icon: Icon(
                  going ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(going ? 'Pause all' : 'Go on'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends ConsumerStatefulWidget {
  const _Item(this.item, {required this.isNext});

  final DownloadItem item;
  final bool isNext;

  @override
  ConsumerState<_Item> createState() => _ItemState();
}

class _ItemState extends ConsumerState<_Item> {
  final _since = Stopwatch()..start();

  /// Bytes in a second, smoothed.
  double? _speed;

  Download get _row => widget.item.row;

  @override
  void didUpdateWidget(_Item old) {
    super.didUpdateWidget(old);
    final before = old.item.row;
    final more = _row.done - before.done;
    if (_row.state != DownloadState.running ||
        before.state != DownloadState.running) {
      _speed = null;
      _since.reset();
    } else if (more > 0) {
      final now = more / (_since.elapsedMilliseconds.clamp(1, 60000) / 1000);
      _speed = _speed == null ? now : _speed! * .7 + now * .3;
      _since.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final service = ref.watch(downloadServiceProvider);
    final title = widget.item.title;
    final failed = _row.state == DownloadState.failed;
    final running = _row.state == DownloadState.running;
    final progress = widget.item.progress;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                height: 84,
                child: CoverImage(
                  cover:
                      ref.watch(keptCoverProvider(title.key)).value ??
                      title.cover,
                  title: title.name,
                  radius: 14,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _row.unitTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      title.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    if (failed)
                      Text(
                        _row.problem ?? 'It did not work.',
                        style: TextStyle(color: colors.error),
                      )
                    else ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: TweenAnimationBuilder(
                          tween: Tween(end: progress ?? 0.0),
                          duration: Motion.of(context, Motion.glide),
                          builder: (_, value, _) => LinearProgressIndicator(
                            minHeight: 6,
                            value: running && progress == null ? null : value,
                            color: running ? colors.primary : colors.outline,
                            backgroundColor: colors.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _state(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              DownloadButton(_row),
              PopupMenuButton<VoidCallback>(
                tooltip: 'More',
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (_row.state == DownloadState.waiting && !widget.isNext)
                    PopupMenuItem(
                      value: () => service.putFirst(_row),
                      child: const Text('Download next'),
                    ),
                  PopupMenuItem(
                    value: () => service.remove([_row]),
                    child: const Text('Do not download'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _state() {
    final progress = widget.item.progress;
    final speed = _speed;
    return [
      if (_row.state == DownloadState.paused) 'Paused',
      if (progress == null)
        switch (_row.state) {
          DownloadState.waiting => 'Waiting',
          DownloadState.running => 'Starting',
          _ => null,
        }
      else ...[
        '${(progress * 100).floor()}%',
        _row.type == MediaType.manga
            ? '${_row.done} of ${_row.total} pages'
            : '${formatBytes(_row.done)} of ${formatBytes(_row.total)}',
        if (speed != null && _row.type == MediaType.anime)
          '${formatBytes(speed.round())}/s',
      ],
    ].nonNulls.join(', ');
  }
}
