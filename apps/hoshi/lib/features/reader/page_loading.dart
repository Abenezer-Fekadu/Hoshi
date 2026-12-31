import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/widgets/image_store.dart';
import '../../core/widgets/motion.dart';

/// Stands where a page will be, and says how much of it is there.
class PageLoading extends StatefulWidget {
  const PageLoading(this.url, {super.key, this.number});

  final Uri url;

  /// Which page of the chapter it is.
  final int? number;

  @override
  State<PageLoading> createState() => _PageLoadingState();
}

class _PageLoadingState extends State<PageLoading> {
  /// Stays while what arrived is made into a picture.
  Arrived? _last;

  @override
  void didUpdateWidget(PageLoading old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _last = null;
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ListenableBuilder(
      listenable: pagesArriving,
      builder: (context, _) => LoadingRing(
        _last = pagesArriving[widget.url] ?? _last,
        below: widget.number == null ? null : 'Page ${widget.number}',
      ),
    ),
  );
}

/// A ring that fills up. It turns while nobody knows how much there is.
class LoadingRing extends StatelessWidget {
  const LoadingRing(this.arrived, {super.key, this.below});

  final Arrived? arrived;
  final String? below;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final part = switch (arrived) {
      (:final bytes, of: final whole?) => bytes / whole,
      _ => null,
    };
    final inside = switch (arrived) {
      null => null,
      (bytes: _, of: _?) => '${(part! * 100).floor()}%',
      (:final bytes, of: null) => formatBytes(bytes),
    };
    Widget ring(double? value) => CircularProgressIndicator(
      value: value,
      strokeWidth: 5,
      strokeCap: StrokeCap.round,
      backgroundColor: colors.onSurface.withValues(alpha: .12),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        SizedBox.square(
          dimension: 68,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (part == null)
                ring(null)
              else
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: part),
                  duration: Motion.of(context, Motion.standard),
                  curve: Curves.easeOut,
                  builder: (_, value, _) => ring(value),
                ),
              if (inside != null)
                Center(
                  child: Text(
                    inside,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: part == null ? 11 : 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (below case final below?)
          Text(
            below,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
