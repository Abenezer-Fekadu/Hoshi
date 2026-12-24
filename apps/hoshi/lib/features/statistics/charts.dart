import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/statistics.dart';
import '../../core/widgets/motion.dart';

/// Up to three numbers side by side.
class NumberRow extends StatelessWidget {
  const NumberRow(this.numbers, {super.key, this.color});

  final List<(String value, String name)> numbers;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (value, name) in numbers)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: color,
                    ),
                  ),
                ),
                Text(
                  name,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color ?? theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Names with a bar and a number each, all in one colour.
class BarList extends StatelessWidget {
  const BarList(this.bars, {super.key, this.format = _plain});

  final List<(String name, int value)> bars;
  final String Function(int value) format;

  static String _plain(int value) => '$value';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final most = bars.fold(1, (most, bar) => max(most, bar.$2));
    return Column(
      spacing: 12,
      children: [
        for (final (name, value) in bars)
          MergeSemantics(
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: _Growing(
                    builder: (grown) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        // Never quite nothing, unless it is.
                        widthFactor: value == 0
                            ? 0
                            : max(.02, value / most * grown),
                        child: Container(
                          height: 14,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    format(value),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How often each score from 1 to 10 was given.
class ScoreColumns extends StatelessWidget {
  const ScoreColumns(
    this.counts, {
    super.key,
    this.noun = 'title',
    this.plural = 'titles',
    this.format = BarList._plain,
  });

  final List<int> counts;

  /// What was given a score, or who gave it.
  final String noun;
  final String plural;
  final String Function(int value) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final most = counts.reduce(max);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, count) in counts.indexed)
            Expanded(
              child: Tooltip(
                message:
                    'Scored ${index + 1}: ${format(count)} '
                    '${count == 1 ? noun : plural}',
                triggerMode: TooltipTriggerMode.tap,
                child: Column(
                  children: [
                    Expanded(
                      child: _Growing(
                        builder: (grown) => Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // Only the highest is named; the rest on tapping.
                            if (count == most)
                              Text(
                                format(count),
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: theme.textTheme.labelLarge,
                              ),
                            Flexible(
                              child: FractionallySizedBox(
                                heightFactor: count == 0
                                    ? 0
                                    : max(.03, count / most * grown),
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(color: theme.colorScheme.outlineVariant),
                    const SizedBox(height: 4),
                    Text(
                      '${index + 1}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A square for each day of the last months, stronger the more was watched
/// or read.
class ActivityCalendar extends StatelessWidget {
  const ActivityCalendar(this.activity, {super.key, required this.unit});

  final ActivityStatistics activity;

  /// "episode" or "chapter".
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final names = MaterialLocalizations.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final most = activity.byDay.values.fold(1, max);

    // Four steps are as many as can be told apart.
    int stepOf(int count) => (count / most * 4).ceil();
    Color shade(int step) => step == 0
        ? colors.surfaceContainerHighest
        : Color.lerp(colors.surfaceContainerHighest, colors.primary, step / 4)!;

    return LayoutBuilder(
      builder: (context, space) {
        const gap = 3.0;
        final weeks = (space.maxWidth / 21).floor().clamp(4, 26);
        final size = min(20.0, (space.maxWidth + gap) / weeks - gap);
        final monday = activity.today.subtract(
          Duration(days: activity.today.weekday - 1),
        );
        final first = monday.subtract(Duration(days: 7 * (weeks - 1)));

        Widget day(DateTime day) {
          if (day.isAfter(activity.today)) {
            return SizedBox.square(dimension: size);
          }
          final count = activity.byDay[day] ?? 0;
          return Tooltip(
            message:
                '${names.formatShortDate(day)}: $count '
                '$unit${count == 1 ? '' : 's'}',
            triggerMode: TooltipTriggerMode.tap,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: shade(stepOf(count)),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: gap,
              children: [
                for (var week = 0; week < weeks; week++)
                  Column(
                    spacing: gap,
                    children: [
                      for (var weekday = 0; weekday < 7; weekday++)
                        day(first.add(Duration(days: week * 7 + weekday))),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              spacing: gap,
              children: [
                Expanded(
                  child: Text(
                    'Since ${names.formatShortMonthDay(first)}',
                    style: small,
                  ),
                ),
                Text('Less ', style: small),
                for (var step = 0; step <= 4; step++)
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: shade(step),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                Text(' More', style: small),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Lets a chart rise from its baseline once.
class _Growing extends StatelessWidget {
  const _Growing({required this.builder});

  final Widget Function(double grown) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: Motion.of(context, const Duration(milliseconds: 700)),
    curve: Motion.settle,
    builder: (_, grown, _) => builder(grown),
  );
}
