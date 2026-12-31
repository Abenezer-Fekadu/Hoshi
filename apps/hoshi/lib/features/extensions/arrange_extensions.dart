import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';
import 'extension_widgets.dart';

/// Lets the person put their extensions for [type] in an order.
Future<void> arrangeExtensions(BuildContext context, MediaType type) =>
    showFloatingSheet<void>(
      context,
      title: 'Order for ${type.name}',
      subtitle: 'A new title is looked for from the top down',
      icon: Icons.swap_vert_rounded,
      builder: (_) => _Arrange(type),
    );

class _Arrange extends ConsumerStatefulWidget {
  const _Arrange(this.type);

  final MediaType type;

  @override
  ConsumerState<_Arrange> createState() => _ArrangeState();
}

class _ArrangeState extends ConsumerState<_Arrange> {
  /// Kept here, so that nothing jumps back until it is saved.
  late final List<InstalledExtension> _installed = [
    ...ref.read(orderedExtensionsProvider(widget.type)).value ?? const [],
  ];

  late final _pinned = idsIn(
    ref.read(preferencesProvider).get(Settings.pinnedExtensions),
  );

  late final int _pins = _installed.where(_isPinned).length;

  bool _isPinned(InstalledExtension extension) =>
      _pinned.contains(extension.id);

  Future<void> _move(int from, int target) async {
    // The pinned ones stay above the others.
    final to = from < _pins
        ? math.min(target, _pins - 1)
        : math.max(target, _pins);
    setState(() => _installed.insert(to, _installed.removeAt(from)));
    final preferences = ref.read(preferencesProvider.notifier);
    await preferences.set(
      Settings.extensionOrder(widget.type),
      _installed.map((extension) => extension.id).join(','),
    );
    // Otherwise the one that was chosen there would still go first.
    await preferences.set(Settings.source(widget.type), '');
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
            leading: ExtensionBadge(
              extension.manifest,
              size: 38,
              marked: false,
            ),
            title: Text(extension.manifest.name),
            subtitle: _isPinned(extension) ? const Text('Pinned') : null,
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
