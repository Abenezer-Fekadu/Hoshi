import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;
import 'package:tracker_api/tracker_api.dart';

import '../../app/card_style.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart' show NewUnit, catalogueId;
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/releases/calendar.dart';
import '../../core/releases/releases.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/card_carousel.dart' show FeatureCard;
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../media/list_editor.dart';
import '../news/new_units_page.dart' show newUnitRoute;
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
    this.ids = const {},
  });

  /// The names that the title has in the app.
  final Set<String> ids;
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

/// What comes out, day by day.
class CalendarPage extends ConsumerWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(myListProvider(MediaType.anime));
    // Without a list there is nothing to choose from.
    final signedIn = !lists.hasValue || lists.value != null;
    final mine = ref.setting(Settings.calendarMine) && signedIn;
    return Scaffold(
      body: PageColumn(
        child: CalendarView(
          span: Settings.calendarSpan,
          mine: mine,
          onShowAll: () => ref.change(Settings.calendarMine, false),
          header: PageHeader(
            title: 'Calendar',
            back: true,
            trailing: signedIn
                ? PillSwitch(
                    options: const {true: 'My list', false: 'All'},
                    optionWidth: 68,
                    value: mine,
                    onChanged: (on) => ref.change(Settings.calendarMine, on),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// The calendar itself: some days, and below them what comes out then.
class CalendarView extends ConsumerStatefulWidget {
  const CalendarView({
    super.key,
    required this.span,
    required this.mine,
    this.header,
    this.onShowAll,
    this.onRefresh,
  });

  /// Which setting says what days to show.
  final Choice<CalendarSpan> span;

  /// Only what the person follows.
  final bool mine;
  final Widget? header;

  /// Offered where there is nothing for this person.
  final VoidCallback? onShowAll;

  /// What else to do when the page is pulled down.
  final Future<void> Function()? onRefresh;

  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  var _kind = _Kind.all;

  /// Weeks or months from now.
  var _steps = 0;

  /// The only day to show, or null for all of them.
  DateTime? _day;

  void _move(int steps) => setState(() {
    _steps += steps;
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final span = ref.setting(widget.span);
    final month = span == CalendarSpan.month;
    final mine = widget.mine;
    final now = DateTime.now();
    final (:from, :to) = daysOf(span, now, _steps);
    final key = (from: from, to: to, mine: mine);
    final airing = ref.watch(airingProvider(key));
    final chapters = ref.watch(chapterDaysProvider);
    final items = _items(
      airing.value ?? const [],
      chapters.value,
      mine ? ref.watch(newUnitsProvider).value ?? const [] : const [],
      from,
      to,
    );
    final today = dayFrom(now);
    final days = [
      for (var day = from; day.isBefore(to); day = dayFrom(day, 1)) day,
    ];
    final shown = _day != null
        ? [_day!]
        // A month begins with a lot that has been.
        : month && _steps == 0
        ? [
            for (final day in days)
              if (!day.isBefore(today)) day,
          ]
        : days;
    int countOf(DateTime day) => items[day]?.length ?? 0;
    void choose(DateTime day) =>
        setState(() => _day = day == _day ? null : day);

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        ref
            .refresh(airingProvider(key).future)
            .then<void>((_) {}, onError: (_) {}),
        ?widget.onRefresh?.call(),
      ]),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.header case final header?)
            SliverToBoxAdapter(child: header),
          SliverToBoxAdapter(child: _spanBar(context, span, from, to)),
          SliverToBoxAdapter(
            child: month
                ? _MonthGrid(
                    days: days,
                    today: today,
                    chosen: _day,
                    countOf: countOf,
                    onChosen: choose,
                  )
                : _DayStrip(
                    days: days,
                    today: today,
                    chosen: _day,
                    countOf: countOf,
                    onChosen: choose,
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PillSwitch(
                  options: {for (final kind in _Kind.values) kind: kind.label},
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
            ..._agenda(context, shown, items, month: month),
          SliverToBoxAdapter(
            child: _ChapterNote(chapters.value, shown: _kind != _Kind.anime),
          ),
          const SliverToBoxAdapter(child: BottomClearance()),
        ],
      ),
    );
  }

  Map<DateTime, List<_Item>> _items(
    List<Airing> airings,
    ChapterDays? chapters,
    List<NewUnit> found,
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
                ids: {'$catalogueId/${media.ids.anilist}'},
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
                ids: {
                  '${chapter.key.sourceId}/${chapter.key.entryId}',
                  '$catalogueId/${chapter.catalogId}',
                },
                route: chapter.catalogId == null
                    ? Routes.title(chapter.key)
                    : Routes.media(MediaType.manga, chapter.catalogId!),
              ),
            );
      }
    }
    for (final unit in found) {
      final day = dayFrom(unit.foundAt.toLocal());
      if (day.isBefore(from) ||
          !day.isBefore(to) ||
          _kind == _Kind.anime && unit.type != MediaType.anime ||
          _kind == _Kind.manga && unit.type != MediaType.manga) {
        continue;
      }
      // Found some time after it came out, and that day is known already.
      final id = '${unit.sourceId}/${unit.entryId}';
      final known = [for (var i = 0; i < 7; i++) ...?items[dayFrom(day, -i)]]
          .any((item) => !item.expected && item.ids.contains(id));
      if (known) continue;
      items
          .putIfAbsent(day, () => [])
          .add(
            _Item(
              type: unit.type,
              name: unit.name,
              cover: unit.cover,
              label: unit.label,
              day: day,
              route: newUnitRoute(unit),
            ),
          );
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
    final month = span == CalendarSpan.month;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter - 8, 0, gutter - 8, 10),
      child: Row(
        children: [
          IconButton(
            tooltip: month ? 'The month before' : 'The week before',
            onPressed: _steps <= (month ? -2 : -4) ? null : () => _move(-1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: PopupMenuButton<CalendarSpan>(
              tooltip: 'Choose the days',
              initialValue: span,
              onSelected: (span) {
                ref.change(widget.span, span).ignore();
                setState(() {
                  _steps = 0;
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
                            month
                                ? words.formatMonthYear(from)
                                : '${words.formatShortMonthDay(from)} to '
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
            tooltip: month ? 'The month after' : 'The week after',
            onPressed: _steps >= (month ? 2 : 8) ? null : () => _move(1),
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
    required bool month,
  }) {
    final mine = widget.mine;
    final full = [
      for (final day in days)
        if (items[day] case final list?) (day, list),
    ];
    if (full.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: MessageView(
            icon: Icons.event_busy_rounded,
            title: _day != null
                ? 'Nothing on this day'
                : !month
                ? 'A quiet week'
                : _steps == 0
                ? 'Nothing more this month'
                : 'A quiet month',
            message: mine
                ? 'Nothing that you follow comes out then.'
                : 'Nothing is known to come out then.',
            action: mine && widget.onShowAll != null
                ? OutlinedButton(
                    onPressed: widget.onShowAll,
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

/// A month, a week in each row. Choosing a day hides the rest below.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.days,
    required this.today,
    required this.chosen,
    required this.countOf,
    required this.onChosen,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime? chosen;
  final int Function(DateTime day) countOf;
  final ValueChanged<DateTime> onChosen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final empty = days.first.weekday - 1;
    final weeks = ((empty + days.length) / 7).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        spacing: 5,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final name in _DayStrip._names)
                  Expanded(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var week = 0; week < weeks; week++)
            Row(
              spacing: 5,
              children: [
                for (var i = week * 7 - empty; i < week * 7 - empty + 7; i++)
                  Expanded(
                    child: i < 0 || i >= days.length
                        ? const SizedBox(height: 50)
                        : _cell(context, days[i], theme, colors),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime day,
    ThemeData theme,
    ColorScheme colors,
  ) {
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
      radius: 14,
      selected: selected,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(day)}'
          ', $count',
      onTap: () => onChosen(day),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.standard),
        height: 50,
        decoration: BoxDecoration(
          color: selected
              ? colors.primary
              : count > 0
              ? colors.surfaceContainerHighest
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: day == today ? colors.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.titleMedium?.copyWith(color: color),
              ),
              Text(
                count == 0 ? '' : '$count',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? color : colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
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
        radius: cornerRadius,
        child: ClipRRect(
          borderRadius: context.corner(cornerRadius),
          child: SizedBox(
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _Backdrop(item),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: out
                              ? FeatureCard.text.withValues(alpha: .18)
                              : colors.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          time,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: out ? FeatureCard.text : colors.onPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: FeatureCard.text,
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          text: item.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                          children: [
                            if (state.isNotEmpty)
                              TextSpan(
                                text: '  $state',
                                style: TextStyle(
                                  color: FeatureCard.mutedText,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: FeatureCard.text,
                        ),
                      ),
                    ],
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

/// The picture of a title behind its card: the wide one if there is one, else
/// the upper part of the cover, where the faces are. Dark in every theme, so
/// that white text can be read on it.
class _Backdrop extends StatelessWidget {
  const _Backdrop(this.item);

  final _Item item;

  @override
  Widget build(BuildContext context) {
    final banner = item.media?.banner;
    final picture = banner ?? item.cover;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF14171E)),
        if (picture != null)
          Image(
            image: remoteImageProvider(picture),
            fit: BoxFit.cover,
            alignment: banner == null
                ? const Alignment(0, -.5)
                : Alignment.center,
            errorBuilder: (_, _, _) => CoverWash(cover: item.cover),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xF20B0D12), Color(0xA60B0D12), Color(0x260B0D12)],
              stops: [0, .5, 1],
            ),
          ),
        ),
      ],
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
