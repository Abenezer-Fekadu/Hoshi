import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/format.dart';
import '../../core/widgets/motion.dart';
import 'reader_chapter.dart';
import 'reader_controller.dart';

/// Whether a chapter that was asked for is on its way.
sealed class Fetching {
  const Fetching();
}

class Underway extends Fetching {
  const Underway();
}

class Failed extends Fetching {
  const Failed(this.problem);

  final String problem;
}

/// What stands between two chapters: the one that ended and the one that
/// begins. Which of them is called what depends on where the person is.
class ChapterJoin extends StatelessWidget {
  const ChapterJoin(
    this.join, {
    super.key,
    required this.controller,
    required this.fetching,
    required this.onFetch,
    this.reversed = false,
    this.sideways = false,
  });

  final JoinItem join;
  final ReaderController controller;

  /// How it goes with chapters that are not here yet, by their id.
  final ValueListenable<Map<String, Fetching>> fetching;
  final ValueChanged<MediaUnit> onFetch;

  /// Whether what comes next is above.
  final bool reversed;

  /// Whether what comes next is to the side.
  final bool sideways;

  @override
  Widget build(BuildContext context) {
    final before = join.before?.open.unit ?? join.after!.open.previous;
    final after = join.after?.open.unit ?? join.before!.open.next;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, fetching]),
      builder: (context, _) {
        final ended = join.sideOf(controller.chapter).id == join.before?.id;
        final missing = join.before == null ? before : after;
        final state = missing == null ? null : fetching.value[missing.id];
        final isOpen = join.before != null && join.after != null;
        final rows = [
          if (before != null) _Name(ended ? 'Finished' : 'Before this', before),
          if (after != null)
            _Name(ended ? 'Up next' : 'You are reading', after, large: true),
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            // Long names and large letters should not break it.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: sideways ? 300 : 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    if (rows.length == 2) ...[
                      rows[reversed ? 1 : 0],
                      _Line(
                        reversed
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                      ),
                      rows[reversed ? 0 : 1],
                    ] else
                      ...rows,
                    if (_gap(before, after) case final gap?)
                      Text(
                        gap,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (after == null) ...[
                      const Text('You are up to date.'),
                      OutlinedButton(
                        onPressed: () => context.pop(),
                        child: const Text('Close'),
                      ),
                    ] else if (!isOpen)
                      _state(context, state, missing!),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _state(BuildContext context, Fetching? state, MediaUnit unit) =>
      switch (state) {
        Failed(:final problem) => Column(
          spacing: 10,
          children: [
            Text(problem, textAlign: TextAlign.center),
            FilledButton.tonal(
              onPressed: () => onFetch(unit),
              child: const Text('Try again'),
            ),
          ],
        ),
        _ => const SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
      };

  /// Whether the source leaves something out here.
  static String? _gap(MediaUnit? before, MediaUnit? after) {
    final from = before?.number, to = after?.number;
    if (from == null || to == null || to.floor() - from.floor() < 2) {
      return null;
    }
    final count = to.floor() - from.floor() - 1;
    return count == 1
        ? 'A chapter in between is missing'
        : '$count chapters in between are missing';
  }
}

class _Name extends StatelessWidget {
  const _Name(this.label, this.unit, {this.large = false});

  final String label;
  final MediaUnit unit;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final date = unit.publishedAt;
    return Column(
      spacing: 2,
      children: [
        AnimatedSwitcher(
          duration: Motion.of(context, Motion.standard),
          child: Text(
            label,
            key: ValueKey(label),
            style: theme.textTheme.labelLarge?.copyWith(color: colors.primary),
          ),
        ),
        Text(
          unit.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: large
              ? theme.textTheme.titleLarge
              : theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
        ),
        if (date != null)
          Text(
            formatDay(context, date.toLocal()),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      const Expanded(child: Divider()),
      Icon(icon, color: Theme.of(context).colorScheme.outline),
      const Expanded(child: Divider()),
    ],
  );
}
