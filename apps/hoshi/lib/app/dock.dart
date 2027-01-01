import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/widgets/floating.dart';
import '../core/widgets/motion.dart';
import 'card_style.dart';

class DockItem {
  const DockItem(
    this.label,
    this.icon,
    this.selectedIcon, {
    this.badge = 0,
    this.busy = false,
    this.progress,
    this.note,
    this.again,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// How much there is to look at.
  final int badge;

  /// Whether something is going on there, and how far it is from 0 to 1 if
  /// that is known. Drawn as a ring around the icon.
  final bool busy;
  final double? progress;

  /// What the [badge] or ring stands for, read aloud.
  final String? note;

  /// What another tap does while its page is open, in a few words.
  final String? again;
}

/// The floating navigation. The highlight glides to the chosen item while that
/// item opens up to show its name and the last one closes.
class Dock extends StatefulWidget {
  const Dock({
    super.key,
    required this.items,
    required this.index,
    required this.onSelected,
    this.showsLabel = true,
    this.scale = 1,
  });

  static const double height = 66;

  final List<DockItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  /// Whether the chosen item opens up to show its name.
  final bool showsLabel;

  /// How large all of it is, where there is room.
  final double scale;

  @override
  State<Dock> createState() => _DockState();
}

class _DockState extends State<Dock> with SingleTickerProviderStateMixin {
  static const _inset = 7.0;
  static const _itemWidth = 54.0;

  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.glide,
    value: 1,
  );

  /// How open each item was when the current movement began. These always add
  /// up to one, also when a movement is interrupted halfway.
  late List<double> _from = _goal();

  List<double> _goal() => [
    for (var i = 0; i < widget.items.length; i++) i == widget.index ? 1 : 0,
  ];

  List<double> _now() {
    final t = Motion.spring.transform(_controller.value);
    final goal = _goal();
    return [for (final (i, from) in _from.indexed) from + (goal[i] - from) * t];
  }

  @override
  void didUpdateWidget(Dock old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final t = Motion.spring.transform(_controller.value);
    _from = [
      for (final (i, from) in _from.indexed)
        from + ((i == old.index ? 1 : 0) - from) * t,
    ];
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller
        ..duration = Motion.glide
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final labelWidths = [
      for (final item in widget.items)
        widget.showsLabel ? _measure(item.label, style, scaler) + 14 : 0.0,
    ];
    // Shrinks rather than overflows on small phones with large text.
    return SizedBox(
      height: Dock.height * widget.scale,
      child: FittedBox(
        alignment: Alignment.bottomCenter,
        child: FloatingPanel(
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) =>
                  _row(context, labelWidths, style, scaler),
            ),
          ),
        ),
      ),
    );
  }

  double _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _row(
    BuildContext context,
    List<double> labelWidths,
    TextStyle style,
    TextScaler scaler,
  ) {
    final colors = Theme.of(context).colorScheme;
    final open = _now();
    var total = 0.0, left = 0.0, width = 0.0;
    final widths = <double>[];
    for (final (i, amount) in open.indexed) {
      widths.add(_itemWidth + labelWidths[i] * math.max(0, amount));
      left += total * amount;
      width += widths[i] * amount;
      total += widths[i];
    }
    return SizedBox(
      width: total,
      height: Dock.height - _inset * 2,
      child: Stack(
        children: [
          PositionedDirectional(
            start: left,
            width: width,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: context.corner(26),
              ),
            ),
          ),
          Row(
            children: [
              for (final (i, item) in widget.items.indexed)
                SizedBox(
                  width: widths[i],
                  height: double.infinity,
                  child: _item(
                    item,
                    i,
                    open[i].clamp(0, 1),
                    colors,
                    style,
                    scaler,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(
    DockItem item,
    int index,
    double open,
    ColorScheme colors,
    TextStyle style,
    TextScaler scaler,
  ) {
    final selected = index == widget.index;
    final color = Color.lerp(colors.onSurfaceVariant, colors.onPrimary, open)!;
    final updates = item.note != null
        ? ', ${item.note}'
        : item.badge > 0
        ? ', ${item.badge} new'
        : '';
    return Tooltip(
      message: switch (item.again) {
        final again? when selected => 'Tap again to $again',
        _ => selected && widget.showsLabel ? '' : item.label,
      },
      excludeFromSemantics: true,
      child: Pressable(
        onTap: () => widget.onSelected(index),
        label:
            '${item.label}$updates'
            '${selected && item.again != null ? '. Tap again to ${item.again}' : ''}',
        selected: selected,
        radius: 26,
        // The name is laid out in full and uncovered as the item opens.
        child: ClipRect(
          child: OverflowBox(
            alignment: AlignmentDirectional.centerStart,
            maxWidth: double.infinity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: _itemWidth,
                  child: Center(
                    child: Badge.count(
                      count: item.badge,
                      isLabelVisible: item.badge > 0,
                      child: SizedBox.square(
                        dimension: item.busy ? 38 : 24,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (item.busy)
                              Positioned.fill(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  value: item.progress,
                                  color: selected ? color : colors.primary,
                                  backgroundColor: color.withValues(alpha: .2),
                                ),
                              ),
                            Icon(
                              selected ? item.selectedIcon : item.icon,
                              color: color,
                              size: item.busy ? 20 : 24,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.showsLabel)
                  Opacity(
                    opacity: open,
                    child: Transform.translate(
                      offset: const Offset(-6, 0),
                      child: Text(
                        item.label,
                        textScaler: scaler,
                        style: style.copyWith(color: color),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
