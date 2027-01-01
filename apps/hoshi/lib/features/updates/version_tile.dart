import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/updates/updates.dart';
import '../settings/settings_widgets.dart' show RowIcon;
import 'update_sheet.dart';

/// The version that is running, and whether there is a newer one.
class VersionTile extends ConsumerWidget {
  const VersionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final (:releases, :checking, :error) = ref.watch(updateCheckProvider);
    final newest = ref.watch(newReleaseProvider);
    final install = ref.watch(installProvider);
    // Also without a connection, when nobody can say whether it is the newest.
    final ready = switch (install) {
      InstallReady(:final version)
          when newest == null || newest.version == version =>
        version,
      _ => null,
    };
    return ListTile(
      leading: const RowIcon(Icons.star_rounded),
      title: Text('Hoshi ${version ?? ''}'),
      subtitle: Text(
        ready != null
            ? '$ready is downloaded'
            : install is InstallDownloading && newest != null
            ? 'Downloading ${newest.version}, '
                  '${(install.progress * 100).floor()}%'
            : checking
            ? 'Looking for updates'
            : newest != null
            ? '${newest.version} is available'
            : error ?? (releases == null ? 'Installed' : 'Up to date'),
      ),
      trailing: ready != null
          ? FilledButton(
              onPressed: () => ref.read(installProvider.notifier).install(),
              child: const Text('Install'),
            )
          : newest != null
          ? FilledButton(
              onPressed: () => showUpdate(context, newest),
              child: const Text('Update'),
            )
          : TextButton(
              onPressed: checking
                  ? null
                  : () => ref.read(updateCheckProvider.notifier).check(),
              child: const Text('Check'),
            ),
    );
  }
}
