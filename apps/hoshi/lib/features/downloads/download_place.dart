import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/downloads/downloads.dart';
import '../../core/downloads/other_app.dart';
import '../../core/downloads/places.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../settings/settings_widgets.dart' show RowIcon;

typedef _Here = ({String path, String name, DiskSpace? space, bool exists});

/// Where downloads are now, and how much room is left there.
final downloadPlaceProvider = FutureProvider.autoDispose<_Here>((ref) async {
  final chosen = ref.watch(
    preferencesProvider.select((p) => p.get(Settings.downloadFolder)),
  );
  final path = chosen.isEmpty ? (await ownDownloadFolder()).path : chosen;
  final places = await downloadPlaces();
  // A memory card may have been taken out.
  final exists =
      chosen.isEmpty ||
      await Directory(path).exists() ||
      await Directory(path).parent.exists();
  return (
    path: path,
    name:
        places.where((place) => place.path == chosen).firstOrNull?.name ??
        'A folder you chose',
    space: exists ? await spaceAt(path) : null,
    exists: exists,
  );
});

/// The folder, a bar for the space, and the way to another place.
class DownloadPlaceCard extends ConsumerWidget {
  const DownloadPlaceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final here = ref.watch(downloadPlaceProvider).value;
    final service = ref.watch(downloadServiceProvider);
    final items = ref.watch(downloadsProvider).value ?? const <DownloadItem>[];
    final used = items.fold(0, (sum, item) => sum + item.row.bytes);
    final space = here?.space;
    return ValueListenableBuilder(
      valueListenable: service.moving,
      builder: (context, moving, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const RowIcon(Icons.folder_rounded),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    here?.name ?? '',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: here == null || moving != null
                      ? null
                      : () => _choose(context, ref),
                  child: const Text('Change'),
                ),
              ],
            ),
            if (here != null)
              Tooltip(
                message: 'Hold to copy',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: here.path)).ignore();
                    showMessage(context, 'Copied');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      here.path,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            if (here != null && !here.exists)
              Text(
                'This place cannot be reached right now. Was a memory card '
                'taken out?',
                style: TextStyle(color: colors.error),
              ),
            if (moving != null) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: moving,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              const Text('Moving your downloads. Leave Hoshi open.'),
            ] else if (space != null && space.total > 0) ...[
              const SizedBox(height: 12),
              _SpaceBar(used: used, space: space),
              const SizedBox(height: 8),
              Text(
                '${formatBytes(used)} by Hoshi, ${formatBytes(space.free)} of '
                '${formatBytes(space.total)} free',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Future<bool> _allow(BuildContext context) async =>
      context.mounted &&
      await confirm(
        context,
        title: 'Android protects this folder',
        message:
            'To keep downloads there, Hoshi needs the right to manage files, '
            'which you switch on on the next page. Hoshi uses it for this '
            'folder only, and you can take it back at any time.\n\n'
            'A folder inside Download or Documents works without it.',
        action: 'Continue',
        icon: Icons.folder_rounded,
      );

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final places = await downloadPlaces();
    if (!context.mounted) return;
    final now = ref.read(preferencesProvider).get(Settings.downloadFolder);
    const other = '?';
    var chosen = await showFloatingSheet<String>(
      context,
      title: 'Keep downloads in',
      subtitle: 'What is there already is moved along',
      icon: Icons.folder_rounded,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          for (final place in places)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 4,
              ),
              title: Text(place.name),
              subtitle: Text(place.note),
              trailing: place.path == now
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(context, place.path),
            ),
          if (canPickPlace)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 4,
              ),
              title: const Text('Choose a folder'),
              subtitle: Text(
                Platform.isAndroid
                    ? 'Anywhere on the phone or its memory card'
                    : 'Anywhere on this computer',
              ),
              trailing: places.every((place) => place.path != now)
                  ? const Icon(Icons.check_rounded)
                  : const Icon(Icons.create_new_folder_rounded),
              onTap: () => Navigator.pop(context, other),
            ),
        ],
      ),
    );
    if (chosen == other) {
      if (!context.mounted) return;
      try {
        chosen = await pickPlace(allow: () => _allow(context));
      } on PlaceProblem catch (problem) {
        if (context.mounted) showMessage(context, problem.message);
        return;
      }
    }
    if (chosen == null || chosen == now || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final to = chosen;
    final folder = to.isEmpty ? await ownDownloadFolder() : Directory(to);
    final preferences = ref.read(preferencesProvider.notifier);
    try {
      await ref
          .read(downloadServiceProvider)
          .moveTo(folder, () => preferences.set(Settings.downloadFolder, to));
      showMessageOn(messenger, 'Downloads are kept there from now on');
    } on FileSystemException catch (error) {
      debugPrint('Not moved: $error');
      showMessageOn(
        messenger,
        'That did not work, so they stay where they are. Is there enough '
        'space, and may Hoshi write there?',
      );
    }
  }
}

class _SpaceBar extends StatelessWidget {
  const _SpaceBar({required this.used, required this.space});

  final int used;
  final DiskSpace space;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ours = used / space.total;
    final others = 1 - space.free / space.total - ours;
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        height: 10,
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              // Always enough to be seen.
              Container(
                width: used == 0
                    ? 0
                    : (constraints.maxWidth * ours)
                          .clamp(4, constraints.maxWidth)
                          .toDouble(),
                color: colors.primary,
              ),
              Container(
                width: (constraints.maxWidth * others)
                    .clamp(0, constraints.maxWidth * .9)
                    .toDouble(),
                color: colors.outlineVariant,
              ),
              Expanded(
                child: ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoshi, or another app for episodes.
class DownloadAppRow extends ConsumerWidget {
  const DownloadAppRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps = ref.watch(_appsProvider).value ?? const [];
    final chosen = ref.setting(Settings.downloadApp);
    final name = apps.where((app) => app.id == chosen).firstOrNull?.name;
    return ListTile(
      leading: const RowIcon(Icons.app_shortcut_rounded),
      title: const Text('Download episodes with'),
      subtitle: Text(
        chosen.isEmpty ? 'Hoshi' : name ?? 'An app that is no longer here',
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Choose an app',
        icon: const Icon(Icons.expand_more_rounded),
        onSelected: (id) => ref.change(Settings.downloadApp, id),
        itemBuilder: (_) => [
          for (final app in [(id: '', name: 'Hoshi'), ...apps])
            CheckedPopupMenuItem(
              value: app.id,
              checked: app.id == chosen,
              child: Text(app.name),
            ),
        ],
      ),
    );
  }
}

final _appsProvider = FutureProvider.autoDispose((ref) => downloadApps());
