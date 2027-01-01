import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/widgets/fold.dart';
import '../../core/widgets/motion.dart';

/// A long list in blocks that open and close, as a sliver. Only the one where
/// somebody is begins open. A short list has no blocks.
class UnitBlocks<T> extends StatefulWidget {
  const UnitBlocks({
    super.key,
    required this.items,
    required this.size,
    required this.isCurrent,
    required this.label,
    required this.sliver,
  });

  final List<T> items;

  /// How many are in a block.
  final int size;
  final bool Function(T item) isCurrent;
  final String Function(List<T> items) label;
  final Widget Function(List<T> items) sliver;

  @override
  State<UnitBlocks<T>> createState() => _UnitBlocksState<T>();
}

class _UnitBlocksState<T> extends State<UnitBlocks<T>> {
  /// What somebody opened or closed themselves.
  final _chosen = <int, bool>{};

  @override
  Widget build(BuildContext context) {
    final UnitBlocks(:items, :size, :isCurrent, :label, :sliver) = widget;
    // A few more than a block are not worth a second one.
    if (items.length <= size * 1.2) return sliver(items);
    final current = items.indexWhere(isCurrent) ~/ size;
    return SliverMainAxisGroup(
      slivers: [
        for (var block = 0; block * size < items.length; block++)
          ..._block(
            items.skip(block * size).take(size).toList(),
            open: _chosen[block] ?? block == current,
            onTap: (open) => setState(() => _chosen[block] = !open),
            label: label,
            sliver: sliver,
          ),
      ],
    );
  }

  List<Widget> _block(
    List<T> items, {
    required bool open,
    required ValueChanged<bool> onTap,
    required String Function(List<T>) label,
    required Widget Function(List<T>) sliver,
  }) => [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
        child: Semantics(
          expanded: open,
          child: Pressable(
            radius: cornerRadius,
            onTap: () {
              Haptics.choose();
              onTap(open);
            },
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label(items),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    FoldArrow(open: open),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    if (open) sliver(items),
  ];
}
