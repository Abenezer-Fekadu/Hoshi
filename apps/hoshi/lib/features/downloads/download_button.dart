import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';

/// Shows how a download is doing and does the obvious thing next: start,
/// pause, go on, try again, or offer to delete.
class DownloadButton extends ConsumerWidget {
  const DownloadButton(this.download, {super.key, this.onStart});

  /// Null when it was never asked for.
  final Download? download;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final service = ref.watch(downloadServiceProvider);
    final row = download;
    if (row == null) {
      return IconButton(
        tooltip: 'Download',
        icon: Icon(Icons.download_rounded, color: colors.outline),
        onPressed: onStart,
      );
    }
    return switch (row.state) {
      DownloadState.waiting => IconButton(
        tooltip: 'Waiting. Tap to pause',
        icon: Icon(Icons.schedule_rounded, color: colors.primary),
        onPressed: () => service.pause(row),
      ),
      DownloadState.running => IconButton(
        tooltip: 'Downloading. Tap to pause',
        icon: SizedBox.square(
          dimension: 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                strokeWidth: 3,
                value: row.total == 0
                    ? null
                    : (row.done / row.total).clamp(0, 1),
                backgroundColor: colors.outlineVariant,
              ),
              Icon(Icons.pause_rounded, size: 12, color: colors.primary),
            ],
          ),
        ),
        onPressed: () => service.pause(row),
      ),
      DownloadState.paused => IconButton(
        tooltip: 'Go on downloading',
        icon: Icon(Icons.play_circle_outline_rounded, color: colors.primary),
        onPressed: () => service.resume(row),
      ),
      DownloadState.failed => IconButton(
        tooltip: '${row.problem} Tap to try again',
        icon: Icon(Icons.refresh_rounded, color: colors.error),
        onPressed: () => service.resume(row),
      ),
      DownloadState.done => MenuAnchor(
        menuChildren: [
          MenuItemButton(
            leadingIcon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => service.remove([row]),
            child: const Text('Delete download'),
          ),
        ],
        builder: (_, menu, _) => IconButton(
          tooltip: 'On this device',
          icon: Icon(Icons.download_done_rounded, color: colors.primary),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    };
  }
}
