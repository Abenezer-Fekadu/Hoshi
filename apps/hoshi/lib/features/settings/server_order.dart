import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/sources/video_choice.dart';

/// Servers to drag into an order and to switch off.
class ServerOrder extends StatelessWidget {
  const ServerOrder(
    this.servers, {
    super.key,
    required this.onChanged,
    required this.onMoved,
    required this.onReset,
  });

  final List<KnownServer> servers;
  final ValueChanged<List<KnownServer>> onChanged;

  /// After the order has changed.
  final VoidCallback onMoved;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (servers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Text(
          'Play an episode with an extension that has several servers. They '
          'are listed here from then on.',
        ),
      );
    }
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
      onReorderItem: (from, to) {
        final moved = [...servers];
        moved.insert(to, moved.removeAt(from));
        onChanged(moved);
        onMoved();
      },
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            TextButton(
              onPressed: servers.every((server) => server.on)
                  ? null
                  : () => onChanged([
                      for (final s in servers) (name: s.name, on: true),
                    ]),
              child: const Text('Switch all on'),
            ),
            const Spacer(),
            TextButton(onPressed: onReset, child: const Text('Start over')),
          ],
        ),
      ),
      children: [
        for (final (index, (:name, :on)) in servers.indexed)
          ListTile(
            key: ValueKey(name),
            contentPadding: const EdgeInsets.only(left: 8, right: 12),
            horizontalTitleGap: 4,
            leading: ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  semanticLabel: 'Move $name',
                ),
              ),
            ),
            title: Text(
              name,
              style: TextStyle(color: on ? null : colors.onSurfaceVariant),
            ),
            trailing: Switch(
              value: on,
              onChanged: (value) => onChanged([
                for (final (i, other) in servers.indexed)
                  i == index ? (name: name, on: value) : other,
              ]),
            ),
          ),
      ],
    );
  }
}
