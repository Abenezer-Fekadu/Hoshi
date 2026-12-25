import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/releases/calendar.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../media/list_editor.dart';
import '../settings/settings_widgets.dart' show plainNumber;

/// Leads to the page below.
class CalendarButton extends StatelessWidget {
  const CalendarButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingIconButton(
    icon: Icons.calendar_month_rounded,
    label: 'Calendar',
    onTap: () => context.push(Routes.calendar),
  );
}

enum _Kind {
  all('All'),
  anime('Anime'),
  manga('Manga');

  const _Kind(this.label);

  final String label;
}

/// One line of the calendar.
class _Item {
  const _Item({
    required this.type,
    required this.name,
    required this.cover,
    required this.label,
    required this.day,
    required this.route,
    this.at,
    this.media,
    this.expected = false,
    this.number,
  });

  final MediaType type;
  final String name;
  final RemoteFile? cover;
  final String label;
  final DateTime day;
  final String route;

  /// Null where only the day is known.
  final DateTime? at;
  final CatalogMedia? media;
  final bool expected;
  final double? number;
}

/// What comes out this week, day by day.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  var _kind = _Kind.all;
  var _weeks = 0;

  /// The only day to show, or null for all of them.
  DateTime? _day;

  void _move(int weeks) => setState(() {
    _weeks += weeks;
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final span = ref.setting(Settings.calendarSpan);
    final now = DateTime.now();
    final (:from, :to) = daysOf(span, now, _weeks);
    final lists = ref.watch(myListProvider(MediaType.anime));
    // Without a list there is nothing to choose from.
    final signedIn = !lists.hasValue || lists.value != null;
    final mine = ref.setting(Settings.calendarMine) && signedIn;
    final key = (from: from, to: to, mine: mine);
    final airing = ref.watch(airingProvider(key));
    final chapters = ref.watch(chapterDaysProvider);
    final items = _items(airing.value ?? const [], chapters.value, from, to);
    final days = [for (var i = 0; i < 7; i++) dayFrom(from, i)];
    final shown = _day == null ? days : [_day!];

    return Scaffold(
      body: PageColumn(
        child: RefreshIndicator(
          onRefresh: () => ref
              .refresh(airingProvider(key).future)
              .then<void>((_) {}, onError: (_) {}),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: PageHeader(
                  title: 'Calendar',
                  back: true,
                  trailing: signedIn
                      ? PillSwitch(
                          options: const {true: 'My list', false: 'All'},
                          optionWidth: 68,
                          value: mine,
                          onChanged: (on) =>
                              ref.change(Settings.calendarMine, on),
                        )
                      : null,
                ),
              ),
              SliverToBoxAdapter(child: _spanBar(context, span, from, to)),
              SliverToBoxAdapter(
                child: _DayStrip(
                  days: days,
                  today: dayFrom(now),
                  chosen: _day,
                  countOf: (day) => items[day]?.length ?? 0,
                  onChosen: (day) =>
                      setState(() => _day = day == _day ? null : day),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PillSwitch(
                      options: {
                        for (final kind in _Kind.values) kind: kind.label,
                      },
                      value: _kind,
                      onChanged: (kind) => setState(() => _kind = kind),
                    ),
                  ),
                ),
              ),
              if (airing.hasError && !airing.isLoading && _kind != _Kind.manga)
                SliverToBoxAdapter(
                  child: MessageView.error(
                    airing.error!,
                    onRetry: () => ref.invalidate(airingProvider(key)),
                  ),
                )
              else if (!airing.hasValue && _kind != _Kind.manga)
                SliverList.builder(
                  itemCount: 6,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
                    child: Skeleton(height: 84, radius: cornerRadius),
                  ),
                ),
              if (_kind == _Kind.manga || !airing.isLoading || airing.hasValue)
                ..._agenda(context, shown, items, mine: mine),
              SliverToBoxAdapter(
                child: _ChapterNote(
                  chapters.value,
                  shown: _kind != _Kind.anime,
                ),
              ),
              const SliverToBoxAdapter(child: BottomClearance()),
            ],
          ),
        ),
      ),
    );
  }

  Map<DateTime, List<_Item>> _items(
    List<Airing> airings,
    ChapterDays? chapters,
    DateTime from,
    DateTime to,
  ) {
    final nameOf = ref.watch(titleOfProvider);
    final items = <DateTime, List<_Item>>{};
    if (_kind != _Kind.manga) {
      for (final Airing(:media, :episode, :at) in airings) {
        final day = dayFrom(at);
        final count = media.unitCount;
        items
            .putIfAbsent(day, () => [])
            .add(
              _Item(
                type: MediaType.anime,
                name: nameOf(media),
                cover: media.cover,
                label: count == null || episode > count
                    ? 'Episode $episode'
                    : 'Episode $episode of $count'
                          '${episode == count ? ', the last one' : ''}',
                day: day,
                at: at,
                media: media,
                number: episode.toDouble(),
                route: Routes.media(MediaType.anime, media.ids.anilist),
              ),
            );
      }
    }
    if (_kind != _Kind.anime) {
      for (final chapter in chapters?.days ?? const <ChapterDay>[]) {
        if (chapter.day.isBefore(from) || !chapter.day.isBefore(to)) continue;
        final number = chapter.number;
        items
            .putIfAbsent(chapter.day, () => [])
            .add(
              _Item(
                type: MediaType.manga,
                name: chapter.name,
                cover: chapter.cover,
                label: number == null
                    ? 'Next chapter'
                    : 'Chapter ${plainNumber(number)}',
                day: chapter.day,
                number: number,
                expected: chapter.expected,
                route: chapter.catalogId == null
                    ? Routes.title(chapter.key)
                    : Routes.media(MediaType.manga, chapter.catalogId!),
              ),
            );
      }
    }
    return items;
  }

  Widget _spanBar(
    BuildContext context,
    CalendarSpan span,
    DateTime from,
    DateTime to,
  ) {
    final words = MaterialLocalizations.of(context);
    final last = span == CalendarSpan.week ? to : dayFrom(to, -1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter - 8, 0, gutter - 8, 10),
      child: Row(
        children: [
          IconButton(
            tooltip: 'The week before',
            onPressed: _weeks <= -4 ? null : () => _move(-1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: PopupMenuButton<CalendarSpan>(
              tooltip: 'Choose the days',
              initialValue: span,
              onSelected: (span) {
                ref.change(Settings.calendarSpan, span).ignore();
                setState(() {
                  _weeks = 0;
                  _day = null;
                });
              },
              itemBuilder: (_) => [
                for (final option in CalendarSpan.values)
                  CheckedPopupMenuItem(
                    value: option,
                    checked: option == span,
                    child: Text(option.label),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            '${words.formatShortMonthDay(from)} to '
                            '${words.formatShortMonthDay(last)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 20),
                      ],
                    ),
                    Text(
                      span.label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'The week after',
            onPressed: _weeks >= 8 ? null : () => _move(1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  List<Widget> _agenda(
    BuildContext context,
    List<DateTime> days,
    Map<DateTime, List<_Item>> items, {
    required bool mine,
  }) {
    final full = [
      for (final day in days)
        if (items[day] case final list?) (day, list),
    ];
    if (full.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: MessageView(
            icon: Icons.event_busy_rounded,
            title: _day == null ? 'A quiet week' : 'Nothing on this day',
            message: mine
                ? 'Nothing that you follow comes out then.'
                : 'Nothing is known to come out then.',
            action: mine
                ? OutlinedButton(
                    onPressed: () => ref.change(Settings.calendarMine, false),
                    child: const Text('Show everything'),
                  )
                : null,
          ),
        ),
      ];
    }
    return [
      for (final (day, list) in full) ...[
        SliverToBoxAdapter(
          child: SectionTitle(
            _nameOf(context, day),
            trailing: Text(
              '${list.length}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: list.length,
          itemBuilder: (context, index) => _Row(list[index]),
        ),
      ],
    ];
  }

  static String _nameOf(BuildContext context, DateTime day) {
    final today = dayFrom(DateTime.now());
    if (day == today) return 'Today';
    if (day == dayFrom(today, 1)) return 'Tomorrow';
    if (day == dayFrom(today, -1)) return 'Yesterday';
    return MaterialLocalizations.of(context).formatMediumDate(day);
  }
}

/// The seven days, each with how much comes out. Choosing one hides the rest.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.today,
    required this.chosen,
    required this.countOf,
    required this.onChosen,
  });

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final List<DateTime> days;
  final DateTime today;
  final DateTime? chosen;
  final int Function(DateTime day) countOf;
  final ValueChanged<DateTime> onChosen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Row(
        spacing: 6,
        children: [
          for (final day in days)
            Expanded(
              child: Builder(
                builder: (context) {
                  final count = countOf(day);
                  final selected = day == chosen;
                  final color = selected
                      ? colors.onPrimary
                      : day == today
                      ? colors.primary
                      : count == 0
                      ? colors.onSurfaceVariant
                      : colors.onSurface;
                  return Pressable(
                    radius: 18,
                    selected: selected,
                    label:
                        '${MaterialLocalizations.of(context).formatFullDate(day)}'
                        ', $count',
                    onTap: () => onChosen(day),
                    child: AnimatedContainer(
                      duration: Motion.of(context, Motion.standard),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primary
                            : colors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: day == today
                              ? colors.primary
                              : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          children: [
                            Text(
                              _names[day.weekday - 1],
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: color,
                              ),
                            ),
                            Text(
                              '${day.day}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: color,
                              ),
                            ),
                            Text(
                              count == 0 ? '–' : '$count',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.item);

  final _Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final now = DateTime.now();
    final media = item.media;
    final entry = media == null
        ? null
        : ref.watch(
            listEntryProvider((type: media.type, id: media.ids.anilist)),
          );
    final out = item.at == null ? !item.expected : !item.at!.isAfter(now);
    final String time;
    if (item.at case final at?) {
      time = MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(at),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
    } else {
      time = item.expected ? 'Likely' : 'Out';
    }
    final state = [
      if (item.at case final at?) out ? 'out' : formatUntil(at),
      if (item.expected) 'going by the last ones',
      if (entry != null &&
          entry.progress > 0 &&
          entry.progress < (item.number ?? 0))
        'you are at ${entry.progress}',
    ].join(', ');
    final flight = CoverFlight(
      from: 'calendar-${item.day}-${item.number}',
      id: item.route,
      title: item.name,
      cover: item.cover,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Pressable(
        label: [item.name, item.label, time, state].join(', '),
        onTap: () => context.push(item.route, extra: flight),
        onLongPress: media == null
            ? null
            : () => editListEntry(context, ref, media, item.name),
        child: Card(
          child: SizedBox(
            height: 88,
            child: Row(
              children: [
                SizedBox(
                  width: 68,
                  child: Center(
                    child: Text(
                      time,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: out ? colors.onSurfaceVariant : colors.primary,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: CoverImage(
                    cover: item.cover,
                    title: item.name,
                    radius: 12,
                    heroTag: flight.tag,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (state.isNotEmpty)
                        Text(
                          state,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Why some manga are not there.
class _ChapterNote extends StatelessWidget {
  const _ChapterNote(this.chapters, {required this.shown});

  final ChapterDays? chapters;
  final bool shown;

  @override
  Widget build(BuildContext context) {
    final chapters = this.chapters;
    if (!shown || chapters == null) return const SizedBox.shrink();
    final ChapterDays(:left, :irregular, :unlinked) = chapters;
    final text = left > 0
        ? 'Looking at the dates of $left more manga…'
        : [
            'Nobody announces the dates of chapters. Hoshi works out the next '
                'one from when the last ones came, for manga you read or saved.',
            if (irregular > 0)
              '$irregular of them come at no regular time or give no dates.',
            if (unlinked > 0)
              '$unlinked on your list have not been opened with an extension '
                  'yet.',
          ].join(' ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter + 8, 20, gutter + 8, 0),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
