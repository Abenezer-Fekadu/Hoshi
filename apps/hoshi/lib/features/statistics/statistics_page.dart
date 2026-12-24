import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart' show DownloadState;
import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/statistics.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../accounts/sign_in_sheet.dart';
import 'charts.dart';

/// What the person's list and this device say about them.
class StatisticsPage extends ConsumerWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.setting(Settings.mediaType);
    return Scaffold(
      body: PageColumn(
        child: Column(
          children: [
            const PageHeader(title: 'Statistics', back: true),
            const Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: MediaTypeSwitch(),
              ),
            ),
            Expanded(
              child: FadeSwitcher(
                child: _Statistics(type, key: ValueKey(type)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Statistics extends ConsumerWidget {
  const _Statistics(this.type, {super.key});

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracker = ref.watch(mainTrackerProvider);
    final account = ref.watch(signInProvider(tracker.id)).value?.account;
    final list = ref.watch(myListProvider(type));
    final items = list.value;
    final numbers = items == null ? null : ListStatistics.of(items);
    final activity = ref.watch(activityProvider(type)).value;
    final unit = type == MediaType.anime ? 'episode' : 'chapter';
    final facts = _facts(context, numbers, activity, unit);

    return ListView(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      children: [
        if (numbers != null)
          Entrance(child: _Headline(numbers, type, name: account?.name))
        else if (list.hasError)
          MessageView.error(
            list.error!,
            onRetry: () => ref.invalidate(myListProvider(type)),
          )
        else if (account == null && !list.isLoading)
          _Block(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                Text(
                  'Connect ${tracker.name} to see what your lists say about '
                  'you.',
                ),
                FilledButton(
                  onPressed: () => showSignIn(context, tracker),
                  child: const Text('Connect'),
                ),
              ],
            ),
          )
        else
          const Skeleton(height: 210),
        if (facts.isNotEmpty) ...[
          const SectionTitle('What stands out'),
          Entrance(
            index: 1,
            child: _Block(
              Column(
                spacing: 14,
                children: [
                  for (final (icon, text) in facts)
                    Row(
                      children: [
                        Icon(
                          icon,
                          size: 22,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: Text(text)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
        const SectionTitle('Activity'),
        Entrance(
          index: 2,
          child: _Block(
            activity == null || activity.byDay.isEmpty
                ? Text('What you open on this device shows up here.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 18,
                    children: [
                      _Numbers([
                        ('${activity.streak}', 'days in a row'),
                        ('${activity.byDay.length}', 'active days'),
                        ('${activity.finishedUnits}', '${unit}s finished'),
                      ]),
                      ActivityCalendar(activity, unit: unit),
                    ],
                  ),
          ),
        ),
        if (numbers != null && numbers.titles > 0) ...[
          const SectionTitle('Your lists'),
          Entrance(
            index: 3,
            child: _Block(
              BarList([
                for (final MapEntry(key: status, value: count)
                    in numbers.byStatus.entries)
                  if (count > 0) (status.label(type), count),
              ]),
            ),
          ),
          if (numbers.genres.isNotEmpty) ...[
            const SectionTitle('Favourite genres'),
            _Block(
              BarList([
                for (final MapEntry(key: genre, value: count)
                    in numbers.genres.take(6))
                  (genre, count),
              ]),
            ),
          ],
          if (numbers.meanScore != null) ...[
            const SectionTitle('Scores you gave'),
            _Block(ScoreColumns(numbers.scores)),
          ],
        ],
        const SectionTitle('On this device'),
        _Block(_OnDevice(type, unit)),
      ],
    );
  }

  static List<(IconData, String)> _facts(
    BuildContext context,
    ListStatistics? numbers,
    ActivityStatistics? activity,
    String unit,
  ) {
    final genre = numbers?.genres.firstOrNull;
    final above = numbers?.aboveOthers;
    final weekday = activity?.busiestWeekday;
    return [
      if (genre != null && genre.value > 1)
        (
          Icons.favorite_rounded,
          '${genre.key} is your genre: ${genre.value} of the '
              '${numbers!.started} titles you started.',
        ),
      if (above != null)
        (
          Icons.star_rounded,
          above.abs() < .15
              ? 'You score like everybody else.'
              : 'You score ${above.abs().toStringAsFixed(1)} points '
                    '${above > 0 ? 'higher' : 'lower'} than others do.',
        ),
      if (numbers != null && numbers.unitsLeft > 0)
        (
          Icons.hourglass_bottom_rounded,
          '${numbers.unitsLeft} ${unit}s to go in what you have started.',
        ),
      if (weekday != null)
        (
          Icons.event_rounded,
          '${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1]} '
              'is your busiest day.',
        ),
    ];
  }
}

class _OnDevice extends ConsumerWidget {
  const _OnDevice(this.type, this.unit);

  final MediaType type;
  final String unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(libraryProvider(type)).value?.length ?? 0;
    final downloads = [
      for (final item
          in ref.watch(downloadsProvider).value ?? const <DownloadItem>[])
        if (item.row.type == type && item.row.state == DownloadState.done)
          item.row,
    ];
    final bytes = downloads.fold(0, (sum, row) => sum + row.bytes);
    return InkWell(
      onTap: () => context.push(Routes.downloads),
      child: _Numbers([
        ('$saved', 'titles saved'),
        ('${downloads.length}', '${unit}s kept'),
        (formatBytes(bytes), 'in downloads'),
      ]),
    );
  }
}

/// The one number people come for, on the colour of the app.
class _Headline extends StatelessWidget {
  const _Headline(this.numbers, this.type, {this.name});

  final ListStatistics numbers;
  final MediaType type;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final anime = type == MediaType.anime;
    final timed = numbers.minutes > 0;
    final ink = colors.onPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${name ?? 'You'} ${timed
                  ? 'spent'
                  : anime
                  ? 'watched'
                  : 'read'}',
              style: theme.textTheme.titleMedium?.copyWith(color: ink),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                timed ? formatMinutes(numbers.minutes) : '${numbers.units}',
                maxLines: 1,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: ink,
                  fontSize: 56,
                  letterSpacing: -2,
                ),
              ),
            ),
            Text(
              timed
                  ? 'watching anime'
                  : anime
                  ? 'episodes'
                  : 'chapters',
              style: theme.textTheme.titleMedium?.copyWith(color: ink),
            ),
            const SizedBox(height: 22),
            _Numbers([
              anime
                  ? ('${numbers.units}', 'episodes')
                  : ('${numbers.volumes}', 'volumes'),
              ('${numbers.byStatus[ListStatus.completed]}', 'completed'),
              (numbers.meanScore?.toStringAsFixed(1) ?? '–', 'mean score'),
            ], color: ink),
          ],
        ),
      ),
    );
  }
}

/// Up to three numbers side by side.
class _Numbers extends StatelessWidget {
  const _Numbers(this.numbers, {this.color});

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

class _Block extends StatelessWidget {
  const _Block(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: gutter),
    child: Card(
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}
