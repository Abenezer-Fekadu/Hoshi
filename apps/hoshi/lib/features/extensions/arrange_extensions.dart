import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';
import 'extension_widgets.dart';

/// Lets the person put their extensions in an order.
Future<void> arrangeExtensions(BuildContext context) => showFloatingSheet<void>(
  context,
  title: 'Order of extensions',
  subtitle: 'A new title is looked for from the top down',
  icon: Icons.swap_vert_rounded,
  builder: (_) => const _Arrange(),
);

class _Arrange extends ConsumerStatefulWidget {
  const _Arrange();

  @override
  ConsumerState<_Arrange> createState() => _ArrangeState();
}

class _ArrangeState extends ConsumerState<_Arrange> {
  /// Kept here, so that nothing jumps back until it is saved.
  late final _installed = [
    ...ref.read(installedExtensionsProvider).value ?? const [],
  ];

  Future<void> _move(int from, int to) async {
    setState(() => _installed.insert(to, _installed.removeAt(from)));
    final preferences = ref.read(preferencesProvider.notifier);
    await preferences.set(
      Settings.extensionOrder,
      _installed.map((extension) => extension.id).join(','),
    );
    // Otherwise the one that was chosen there would still go first.
    for (final type in MediaType.values) {
      await preferences.set(Settings.source(type), '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ReorderableListView(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 16),
      proxyDecorator: (child, _, _) => Material(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        elevation: 6,
        child: child,
      ),
      onReorderStart: (_) => Haptics.choose(),
      onReorderItem: _move,
      children: [
        for (final (index, extension) in _installed.indexed)
          ListTile(
            key: ValueKey(extension.id),
            contentPadding: const EdgeInsets.only(left: 24, right: 12),
            leading: ExtensionBadge(extension.manifest, size: 38),
            title: Text(extension.manifest.name),
            trailing: ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  semanticLabel: 'Move ${extension.manifest.name}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}
