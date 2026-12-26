import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart' show NextEpisode;

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/format.dart';
import '../../core/library_repository.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/releases/next_chapter.dart';
import '../../core/sources/episode_facts.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/tracked.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../downloads/download_button.dart';
import '../downloads/start_downloads.dart';
import '../history/history_page.dart' show progressLabel;
import '../settings/settings_widgets.dart' show plainNumber;
import 'unit_actions.dart';
import 'unit_outline.dart';

/// How many downloads to ask for at once.
enum _Several { next, next5, unfinished, bookmarked, all }

/// The episodes or chapters of a title, as a sliver.
class UnitList extends ConsumerStatefulWidget {
  const UnitList(
    this.titleKey,
    this.details, {
    super.key,
    this.tracked = nothingTracked,
    this.next,
  });

  final TitleKey titleKey;
  final MediaDetails details;

  /// How many are finished according to the person's list.
  final Tracked tracked;

  /// When there will be another one, if the catalogue knows.
  final NextEpisode? next;

  @override
  ConsumerState<UnitList> createState() => _UnitListState();
}

class _UnitListState extends ConsumerState<UnitList> {
  var _filter = everything;
  var _filtering = false;

  @override
  Widget build(BuildContext context) {
    final UnitList(:titleKey, :details, :tracked) = widget;
    final type = titleKey.type;
    final manga = type == MediaType.manga;
    final local = titleKey.sourceId == localSourceId;
    final units = details.units;
    final list = ref.setting(Settings.layout(type)) == UnitLayout.list;
    final newestFirst = ref.setting(Settings.newestFirst(type));
    final progress =
        ref.watch(progressProvider(titleKey)).value ??
        const <String, UnitProgress>{};
    final downloads =
        ref.watch(titleDownloadsProvider(titleKey)).value ??
        const <String, Download>{};
    final bookmarks =
        ref.watch(bookmarksProvider(titleKey)).value ?? const <String>{};

    final kinds =
        ref.watch(episodeKindsProvider(titleKey)).value ?? EpisodeKinds.none;

    final filtered = _filter != everything;
    final shown = filterUnits(
      units,
      _filter,
      progress: progress,
      bookmarks: bookmarks,
      downloads: downloads,
      tracked: tracked,
    );
    final outline = withMissing(type, units);
    final missing = outline.whereType<MissingUnits>().fold(
      0,
      (sum, gap) => sum + gap.count,
    );
    // Between the ones that a filter leaves, every number seems to be missing.
    var rows = filtered ? [for (final unit in shown) UnitItem(unit)] : outline;
    if (newestFirst) rows = rows.reversed.toList();

    UnitActions actionsOf(MediaUnit unit) => UnitActions(
      ref,
      titleKey,
      details,
      unit,
      progress: progress[unit.id],
      bookmarked: bookmarks.contains(unit.id),
      download: downloads[unit.id],
      tracked: tracked,
    );

    void download(_Several choice) {
      final wanted =
          [
            for (final unit in units)
              if (!downloads.containsKey(unit.id) &&
                  switch (choice) {
                    _Several.all => true,
                    _Several.bookmarked => bookmarks.contains(unit.id),
                    _ => !isFinished(unit, progress[unit.id], tracked),
                  })
                unit,
          ].take(switch (choice) {
            _Several.next => 1,
            _Several.next5 => 5,
            _ => units.length,
          }).toList();
      if (wanted.isEmpty) {
        showMessage(context, 'There is nothing left to download');
        return;
      }
      if (ref.read(preferencesProvider).get(Settings.downloadApp).isEmpty ||
          manga) {
        showMessage(context, 'Downloading ${_count(wanted.length, manga)}');
      }
      startDownloads(context, ref, titleKey, details.entry, wanted).ignore();
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionTitle(
            manga ? 'Chapters' : 'Episodes',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (units.isNotEmpty)
                  IconButton(
                    tooltip: 'Filter and sort',
                    isSelected: _filtering || filtered,
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => setState(() {
                      _filtering = !_filtering;
                      // A filter out of sight would look like a short list.
                      if (!_filtering) _filter = everything;
                    }),
                  ),
                if (units.isNotEmpty && !local)
                  PopupMenuButton<_Several>(
                    tooltip: 'Download several',
                    icon: const Icon(Icons.download_rounded),
                    onSelected: download,
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: _Several.next,
                        child: Text('Download the next'),
                      ),
                      const PopupMenuItem(
                        value: _Several.next5,
                        child: Text('Download the next 5'),
                      ),
                      const PopupMenuItem(
                        value: _Several.unfinished,
                        child: Text('Download all unfinished'),
                      ),
                      if (bookmarks.isNotEmpty)
                        const PopupMenuItem(
                          value: _Several.bookmarked,
                          child: Text('Download the bookmarked'),
                        ),
                      PopupMenuItem(
                        value: _Several.all,
                        child: Text(
                          'Download all ${_count(units.length, manga)}',
                        ),
                      ),
                    ],
                  ),
                IconButton(
                  tooltip: list ? 'Show as numbers' : 'Show as a list',
                  icon: Icon(
                    list ? Icons.grid_view_rounded : Icons.view_agenda_outlined,
                  ),
                  onPressed: () => ref.change(
                    Settings.layout(type),
                    list ? UnitLayout.grid : UnitLayout.list,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: AnimatedSize(
            duration: Motion.of(context, Motion.standard),
            curve: Motion.settle,
            alignment: Alignment.topCenter,
            child: _filtering
                ? _Filters(
                    _filter,
                    local: local,
                    newestFirst: newestFirst,
                    onChanged: (filter) => setState(() => _filter = filter),
                    onSorted: (on) =>
                        ref.change(Settings.newestFirst(type), on),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ),
        SliverToBoxAdapter(child: _Upcoming(type, details, widget.next)),
        if (missing > 0 && !filtered && !list)
          SliverToBoxAdapter(
            child: _Missing(
              outline.whereType<MissingUnits>().length == 1
                  ? outline.whereType<MissingUnits>().first.label(type)
                  : '${_count(missing, manga)} are missing here',
            ),
          ),
        if (units.isEmpty)
          SliverToBoxAdapter(
            child: MessageView(
              icon: manga ? Icons.menu_book_rounded : Icons.movie_rounded,
              title: manga ? 'No chapters yet' : 'No episodes yet',
            ),
          )
        else if (shown.isEmpty)
          SliverToBoxAdapter(
            child: MessageView(
              icon: Icons.filter_alt_off_rounded,
              title: 'Nothing like that here',
              action: OutlinedButton(
                onPressed: () => setState(() => _filter = everything),
                child: Text(manga ? 'Show all chapters' : 'Show all episodes'),
              ),
            ),
          )
        else if (list)
          SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) => Entrance(
              // Keeps its place when the list is turned around or filtered.
              key: switch (rows[index]) {
                UnitItem(:final unit) => ValueKey(unit.id),
                MissingUnits(:final from) => ValueKey('missing $from $index'),
              },
              index: index < 10 ? index : 0,
              child: switch (rows[index]) {
                UnitItem(:final unit) => _UnitCard(
                  actionsOf(unit),
                  kind: kinds.labelOf(unit),
                ),
                final MissingUnits gap => _Missing(gap.label(type)),
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 74,
                mainAxisExtent: 56,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: shown.length,
              itemBuilder: (context, index) {
                final unit =
                    shown[newestFirst ? shown.length - 1 - index : index];
                return _UnitNumber(
                  actionsOf(unit),
                  unit.number ?? units.indexOf(unit) + 1,
                );
              },
            ),
          ),
      ],
    );
  }
}

/// "1 chapter" or "12 episodes".
String _count(int count, bool manga) =>
    '$count ${manga ? 'chapter' : 'episode'}${count == 1 ? '' : 's'}';

class _Filters extends StatelessWidget {
  const _Filters(
    this.filter, {
    required this.local,
    required this.newestFirst,
    required this.onChanged,
    required this.onSorted,
  });

  final UnitFilter filter;
  final bool local;
  final bool newestFirst;
  final ValueChanged<UnitFilter> onChanged;
  final ValueChanged<bool> onSorted;

  @override
  Widget build(BuildContext context) {
    final (:unfinished, :bookmarked, :downloaded) = filter;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 14),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('Not finished'),
              selected: unfinished,
              onSelected: (on) => onChanged((
                unfinished: on,
                bookmarked: bookmarked,
                downloaded: downloaded,
              )),
            ),
            FilterChip(
              label: const Text('Bookmarked'),
              selected: bookmarked,
              onSelected: (on) => onChanged((
                unfinished: unfinished,
                bookmarked: on,
                downloaded: downloaded,
              )),
            ),
            if (!local)
              FilterChip(
                label: const Text('Downloaded'),
                selected: downloaded,
                onSelected: (on) => onChanged((
                  unfinished: unfinished,
                  bookmarked: bookmarked,
                  downloaded: on,
                )),
              ),
            FilterChip(
              avatar: const Icon(Icons.swap_vert_rounded),
              showCheckmark: false,
              label: const Text('Newest first'),
              selected: newestFirst,
              onSelected: onSorted,
            ),
          ],
        ),
      ),
    );
  }
}

/// When there is more to come.
class _Upcoming extends StatelessWidget {
  const _Upcoming(this.type, this.details, this.next);

  final MediaType type;
  final MediaDetails details;
  final NextEpisode? next;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final String title;
    final String subtitle;
    if (next case final next?) {
      title = 'Episode ${next.number} comes ${formatUntil(next.airsAt)}';
      subtitle = formatMoment(context, next.airsAt);
    } else if (type == MediaType.manga) {
      final expected = expectedNext(details, now: now);
      if (expected == null) return const SizedBox.shrink();
      final days = expected
          .difference(DateTime.utc(now.year, now.month, now.day))
          .inDays;
      title =
          'Next chapter probably '
          '${switch (days) {
            0 => 'any day now',
            1 => 'tomorrow',
            _ => 'in $days days',
          }}';
      subtitle = 'Judging by when the last ones came';
    } else {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Container(
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Icon(Icons.event_rounded, color: colors.primary),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitle),
        ),
      ),
    );
  }
}

/// Says that the site skips something.
class _Missing extends StatelessWidget {
  const _Missing(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter + 8, 2, gutter + 8, 12),
      child: Row(
        spacing: 12,
        children: [
          const Expanded(child: Divider()),
          Icon(Icons.link_off_rounded, size: 16, color: color),
          Flexible(
            flex: 6,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

/// How much of a card to fill. Finished ones are marked in another way.
double _filled(UnitProgress? progress, bool finished) =>
    progress == null || finished || progress.total == 0
    ? 0
    : (progress.position / progress.total).clamp(0, 1).toDouble();

class UnitListSkeleton extends StatelessWidget {
  const UnitListSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.only(top: 32),
    sliver: SliverList.builder(
      itemCount: 5,
      itemBuilder: (_, _) => const Padding(
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
        child: Skeleton(height: 70, radius: cornerRadius),
      ),
    ),
  );
}

class _Fill extends StatelessWidget {
  const _Fill(this.amount);

  final double amount;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: AnimatedFractionallySizedBox(
      duration: Motion.of(context, Motion.glide),
      curve: Motion.settle,
      alignment: AlignmentDirectional.centerStart,
      widthFactor: amount,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.secondaryContainer,
      ),
    ),
  );
}

/// One episode or chapter. The card fills up as it is watched or read.
class _UnitCard extends StatelessWidget {
  const _UnitCard(this.actions, {this.kind});

  /// Such as "Filler".
  final String? kind;

  final UnitActions actions;

  @override
  Widget build(BuildContext context) {
    final UnitActions(:key, :unit, :progress, :completed, :finished) = actions;
    final colors = Theme.of(context).colorScheme;
    final date = unit.publishedAt;
    final subtitle = [
      ?kind,
      if (date != null) MaterialLocalizations.of(context).formatShortDate(date),
      if (finished)
        completed ? 'finished' : 'finished on your list'
      else if (progress != null)
        progressLabel(key.type, progress),
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: SwipeUnit(
          actions,
          child: ColoredBox(
            // Hides what appears behind it while it is pushed aside.
            color: colors.surfaceContainer,
            child: Stack(
              children: [
                _Fill(_filled(progress, finished)),
                // Its own surface, so that the ripple is drawn over the
                // filling.
                Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding: const EdgeInsets.only(left: 20, right: 8),
                    minTileHeight: 70,
                    title: Text.rich(
                      TextSpan(
                        children: [
                          if (actions.bookmarked)
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.bookmark_rounded,
                                  size: 18,
                                  color: colors.primary,
                                  semanticLabel: 'Bookmarked',
                                ),
                              ),
                            ),
                          TextSpan(text: unit.title),
                        ],
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: finished ? colors.outline : null,
                      ),
                    ),
                    subtitle: subtitle.isEmpty
                        ? null
                        : Text(
                            subtitle,
                            style: finished
                                ? TextStyle(color: colors.outline)
                                : null,
                          ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (key.sourceId != localSourceId)
                          DownloadButton(
                            actions.download,
                            onStart: () => actions.startDownload(context),
                          ),
                        IconButton(
                          tooltip: completed
                              ? 'Mark as not finished'
                              : finished
                              ? 'Finished on your list'
                              : 'Mark as finished',
                          icon: Icon(
                            finished
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: completed ? colors.primary : colors.outline,
                          ),
                          onPressed: actions.canToggleFinished
                              ? actions.toggleFinished
                              : null,
                        ),
                      ],
                    ),
                    onTap: () => context.push(Routes.unit(key, unit.id)),
                    onLongPress: () => actions.showMenu(context),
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

/// Just the number, for long series.
class _UnitNumber extends StatelessWidget {
  const _UnitNumber(this.actions, this.number);

  final UnitActions actions;
  final num number;

  @override
  Widget build(BuildContext context) {
    final UnitActions(:key, :unit, :progress, :finished, :bookmarked) = actions;
    final colors = Theme.of(context).colorScheme;
    return Pressable(
      onTap: () => context.push(Routes.unit(key, unit.id)),
      onLongPress: () => actions.showMenu(context),
      label: [
        unit.title,
        if (finished) 'finished',
        if (bookmarked) 'bookmarked',
      ].join(', '),
      radius: 18,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: finished
                  ? colors.surfaceContainerLow
                  : colors.surfaceContainerHigh,
            ),
            _Fill(_filled(progress, finished)),
            Center(
              child: Text(
                plainNumber(number.toDouble()),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: finished ? colors.outline : null),
              ),
            ),
            if (finished)
              Positioned(
                bottom: 4,
                right: 0,
                left: 0,
                child: Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: colors.outline,
                ),
              ),
            if (bookmarked)
              Positioned(
                top: 2,
                right: 10,
                child: Icon(
                  Icons.bookmark_rounded,
                  size: 15,
                  color: colors.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
