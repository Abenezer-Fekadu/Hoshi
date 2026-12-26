import 'package:material_ui/material_ui.dart';

import '../../core/widgets/floating.dart';

/// Lets a person go to the next or previous chapter by pulling past the end
/// or the beginning of this one.
class PullBeyond extends StatefulWidget {
  const PullBeyond({
    super.key,
    required this.axis,
    required this.reversed,
    required this.child,
    this.onNext,
    this.onPrevious,
    this.next,
    this.previous,
  });

  /// The way the pages go.
  final Axis axis;
  final bool reversed;

  /// Null where there is nothing to go to.
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;

  /// What is there.
  final String? next;
  final String? previous;
  final Widget child;

  /// How far to pull.
  static const distance = 110.0;

  @override
  State<PullBeyond> createState() => _PullBeyondState();
}

class _PullBeyondState extends State<PullBeyond> {
  /// Past the end when positive, before the beginning when negative.
  final _pulled = ValueNotifier<double>(0);

  @override
  void dispose() {
    _pulled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification scroll) {
    // A page that is higher than the screen scrolls inside this.
    if (scroll.depth != 0) return false;
    final metrics = scroll.metrics;
    switch (scroll) {
      case OverscrollNotification(:final dragDetails?, :final overscroll)
          when dragDetails.primaryDelta != null:
        _pulled.value += overscroll;
      case ScrollUpdateNotification(:final dragDetails)
          when dragDetails != null:
        // Where lists bounce, they move on past their end.
        _pulled.value = metrics.pixels > metrics.maxScrollExtent
            ? metrics.pixels - metrics.maxScrollExtent
            : metrics.pixels < metrics.minScrollExtent
            ? metrics.pixels - metrics.minScrollExtent
            : 0;
      case ScrollUpdateNotification() || ScrollEndNotification():
        _release();
      default:
    }
    return false;
  }

  void _release() {
    final pulled = _pulled.value;
    if (pulled == 0) return;
    _pulled.value = 0;
    if (pulled.abs() < PullBeyond.distance) return;
    (pulled > 0 ? widget.onNext : widget.onPrevious)?.call();
  }

  @override
  Widget build(BuildContext context) => NotificationListener(
    onNotification: _onScroll,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: ValueListenableBuilder(
            valueListenable: _pulled,
            builder: (context, pulled, _) {
              final name = pulled > 0 ? widget.next : widget.previous;
              final part = (pulled.abs() / PullBeyond.distance).clamp(0.0, 1.0);
              if (part < .08 || name == null) return const SizedBox();
              final side = (pulled > 0) != widget.reversed ? .82 : -.82;
              return Align(
                alignment: widget.axis == Axis.vertical
                    ? Alignment(0, side)
                    : Alignment(side, 0),
                child: Opacity(
                  opacity: (part * 1.6).clamp(0, 1),
                  child: _Bubble(name, part),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.name, this.part);

  final String name;
  final double part;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = part >= 1;
    return FloatingPanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            SizedBox.square(
              dimension: 26,
              child: ready
                  ? Icon(
                      Icons.check_circle_rounded,
                      color: theme.colorScheme.primary,
                    )
                  : CircularProgressIndicator(value: part, strokeWidth: 3),
            ),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    ready ? 'Let go to open it' : 'Keep pulling',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
