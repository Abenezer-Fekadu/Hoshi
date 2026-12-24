import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'extension_providers.dart';

/// Shows what an update brings, and lets the person take it or stay with the
/// version they have.
Future<void> showExtensionUpdate(
  BuildContext context,
  InstalledExtension extension,
  ExtensionListing update,
) => showFloatingSheet<void>(
  context,
  title: 'Update ${extension.manifest.name}?',
  subtitle:
      'From version ${extension.manifest.version} to '
      '${update.manifest.version}',
  icon: Icons.system_update_alt_rounded,
  builder: (_) => _UpdateSheet(extension, update),
);

class _UpdateSheet extends ConsumerStatefulWidget {
  const _UpdateSheet(this.extension, this.update);

  final InstalledExtension extension;
  final ExtensionListing update;

  @override
  ConsumerState<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<_UpdateSheet> {
  var _busy = false;
  String? _error;

  Future<void> _update() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await installUpdate(ref, widget.extension, widget.update);
      if (!mounted) return;
      Navigator.pop(context);
      showMessageOn(
        messenger,
        '${widget.extension.manifest.name} is up to date',
      );
    } on SourceException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorMessage(error);
      });
    }
  }

  void _keep() {
    ref.change(
      Settings.skippedUpdate(widget.extension.id),
      '${widget.update.manifest.version}',
    );
    Navigator.pop(context);
    showMessage(
      context,
      '${widget.extension.manifest.name} stays at version '
      '${widget.extension.manifest.version}. You can still update it on its '
      'page',
    );
  }

  @override
  Widget build(BuildContext context) {
    final before = widget.extension.manifest;
    final after = widget.update.manifest;
    final changes = [
      for (final MapEntry(key: version, value: text) in after.changes.entries)
        if (version > before.version && version <= after.version)
          (version, text),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final newHosts = after.hosts.toSet().difference(before.hosts.toSet());
    final colors = Theme.of(context).colorScheme;
    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : _keep,
          child: Text('Keep version ${before.version}'),
        ),
        FilledButton(
          onPressed: _busy ? null : _update,
          child: Text(_busy ? 'Updating…' : 'Update'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          if (changes.isEmpty)
            const Text('Its maker did not say what changed.'),
          for (final (version, text) in changes)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (changes.length > 1)
                  Text(
                    'Version $version',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                Text(text),
              ],
            ),
          if (newHosts.isNotEmpty)
            Text(
              'It also wants to contact ${newHosts.join(', ')}.',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          Text(
            'Your settings stay as they are. The version you have keeps '
            'working if you do not update.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
        ],
      ),
    );
  }
}

/// Mentions updates that were not mentioned before. They also show as a number
/// on the Extensions tab until they are installed or turned down.
void announceExtensionUpdates(BuildContext context, WidgetRef ref) {
  final updates = ref.read(newUpdatesProvider);
  if (updates.isEmpty) return;
  // Not in the middle of an episode. It is tried again on the next return.
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final preferences = ref.read(preferencesProvider);
  // The updater takes care of these.
  if (preferences.get(Settings.updateExtensions)) return;
  final signature = [
    for (final update in updates.values)
      '${update.manifest.id}:${update.manifest.version}',
  ];
  final known = preferences.get(Settings.announcedUpdates).split(',').toSet();
  if (known.containsAll(signature)) return;
  ref.change(Settings.announcedUpdates, signature.join(','));
  showMessage(
    context,
    updates.length == 1
        ? '${updates.values.single.manifest.name} has an update'
        : '${updates.length} extensions have updates',
    duration: const Duration(seconds: 7),
    action: SnackBarAction(
      label: 'Show',
      onPressed: () => context.go(Routes.extensions),
    ),
  );
}
