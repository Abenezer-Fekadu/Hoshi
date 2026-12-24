import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/updates/updates.dart';
import 'update_sheet.dart';

/// The version that is running, and whether there is a newer one.
class VersionTile extends ConsumerWidget {
  const VersionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final (:releases, :checking, :error) = ref.watch(updateCheckProvider);
    final newest = ref.watch(newReleaseProvider);
    return ListTile(
      title: Text('Hoshi ${version ?? ''}'),
      subtitle: Text(
        checking
            ? 'Looking for updates'
            : newest != null
            ? '${newest.version} is available'
            : error ?? (releases == null ? 'Installed' : 'Up to date'),
      ),
      trailing: newest != null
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
