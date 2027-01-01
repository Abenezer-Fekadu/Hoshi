import 'dart:math' as math;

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
import '../../core/sources/episode_notes.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/links.dart';
import '../../core/tracking/tracked.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../downloads/download_button.dart';
import '../downloads/start_downloads.dart';
import '../history/history_page.dart' show progressLabel;
import '../settings/settings_widgets.dart' show plainNumber;
import '../web/web_page.dart';
import 'unit_actions.dart';
import 'unit_blocks.dart';
import 'unit_outline.dart';
import 'unit_view.dart';
import 'unit_view_sheet.dart';

/// How many downloads to ask for at once.
enum _Several { next, next5, unfinished, bookmarked, all }

/// The episodes or chapters of a title, as a sliver.
class UnitList extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final type = titleKey.type;
    final manga = type == MediaType.manga;
    final local = titleKey.sourceId == localSourceId;
    final units = details.units;
    final chosen = ref.watch(
      preferencesProvider.select((p) => UnitView.of(p, titleKey)),
    );
    // Whether that was set for all titles and not for this one.
    final general = ref.watch(
      preferencesProvider.select(
        (p) => p
            .get(Settings.unitViewOf(titleKey.sourceId, titleKey.entryId))
            .isEmpty,
      ),
    );
    final progress =
        ref.watch(progressProvider(titleKey)).value ??
        const <String, UnitProgress>{};
    final downloads =
        ref.watch(titleDownloadsProvider(titleKey)).value ??
        const <String, Download>{};
    final bookmarks =
        ref.watch(bookmarksProvider(titleKey)).value ?? const <String>{};

    final link = ref.watch(linkProvider(titleKey)).value;

    final kinds =
        ref.watch(episodeKindsProvider(titleKey)).value ?? EpisodeKinds.none;

    final notes = manga || local
        ? EpisodeNotes.none
        : ref.watch(episodeNotesProvider(titleKey)).value ?? EpisodeNotes.none;

    List<MediaUnit> arrange(UnitView view) => arrangeUnits(
      units,
      view,
      progress: progress,
      bookmarks: bookmarks,
      downloads: downloads,
      tracked: tracked,
    );
    var view = chosen;
    var shown = arrange(view);
    // A filter for all titles would make those that are new look empty.
    final setAside = general && shown.isEmpty && units.isNotEmpty;
    if (setAside) {
      view = chosen.unfiltered;
      shown = arrange(view);
    }
    final rows = rowsOf(type, shown, view);
    // Where somebody is: what comes after the last one they finished.
    final inOrder = view.newestFirst ? shown.reversed.toList() : shown;
    final last = inOrder.lastIndexWhere(
      (unit) => isFinished(unit, progress[unit.id], tracked),
    );
    final current = inOrder.isEmpty
        ? null
        : inOrder[math.min(last + 1, inOrder.length - 1)];
    final gaps = rows.whereType<MissingUnits>().toList();
    void showAll() => view.unfiltered
        .saveFor(titleKey, ref.read(preferencesProvider.notifier))
        .ignore();

    UnitActions actionsOf(MediaUnit unit) => UnitActions(
      ref,
      titleKey,
      details,
      unit,
      progress: progress[unit.id],
      bookmarked: bookmarks.contains(unit.id),
      download: downloads[unit.id],
      tracked: tracked,
      link: link,
    );

    List<MediaUnit> wanted(_Several choice) => switch (choice) {
      _Several.next || _Several.next5 || _Several.unfinished => unitsToDownload(
        units,
        progress: progress,
        downloads: downloads,
        tracked: tracked,
        duplicates:
            !manga ||
            !ref.read(preferencesProvider).get(Settings.skipDuplicates),
        most: switch (choice) {
          _Several.next => 1,
          _Several.next5 => 5,
          _ => null,
        },
      ),
      _Several.bookmarked || _Several.all => [
        for (final unit in units)
          if (!downloads.containsKey(unit.id) &&
              (choice == _Several.all || bookmarks.contains(unit.id)))
            unit,
      ],
    };

    void download(List<MediaUnit> wanted) {
      startDownloads(
        context,
        ref,
        titleKey,
        details.entry,
        wanted,
        said: 'Downloading ${spanOf(type, wanted)}',
      ).ignore();
    }

    // Says which ones, because that depends on how far somebody is.
    PopupMenuItem<List<MediaUnit>> several(String label, _Several choice) {
      final found = wanted(choice);
      return PopupMenuItem(
        value: found,
        enabled: found.isNotEmpty,
        height: 60,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            Text(
              found.isEmpty
                  ? 'Nothing left'
                  : choice == _Several.bookmarked
                  ? _count(found.length, manga)
                  : found.length > 5
                  ? '${spanOf(type, found)}, ${found.length} in all'
                  : spanOf(type, found),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionTitle(
            manga ? 'Chapters' : 'Episodes',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (details.webUrl case final url?)
                  IconButton(
                    tooltip: 'Open the page of the source',
                    icon: const Icon(Icons.language_rounded),
                    onPressed: () =>
                        openWebPage(context, url, title: details.entry.title),
                  ),
                if (units.isNotEmpty && !local)
                  PopupMenuButton<List<MediaUnit>>(
                    tooltip: 'Download several',
                    icon: const Icon(Icons.download_rounded),
                    onSelected: download,
                    itemBuilder: (_) => [
                      several('Download the next', _Several.next),
                      several('Download the next 5', _Several.next5),
                      several('Download all unfinished', _Several.unfinished),
                      if (bookmarks.isNotEmpty)
                        several('Download the bookmarked', _Several.bookmarked),
                      several('Download everything', _Several.all),
                    ],
                  ),
                if (units.isNotEmpty)
                  IconButton(
                    tooltip: 'Filter, sort and display',
                    isSelected: chosen.isFiltered,
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => showUnitViewSheet(context, titleKey),
                  ),
              ],
            ),
          ),
        ),
        // A filter out of sight would look like a short list.
        if (chosen.isFiltered && shown.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      setAside
                          ? 'Your filter is “${chosen.filterLabel(type)}”. '
                                'Nothing here fits, so you see them all'
                          : 'Showing ${shown.length} of '
                                '${_count(units.length, manga)}: '
                                '${view.filterLabel(type)}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (setAside)
                    TextButton(
                      onPressed: () => showUnitViewSheet(context, titleKey),
                      child: const Text('Change'),
                    )
                  else
                    TextButton(
                      onPressed: showAll,
                      child: const Text('Show all'),
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(child: _Upcoming(type, details, next)),
        if (gaps.isNotEmpty && view.layout == UnitLayout.grid)
          SliverToBoxAdapter(
            child: _Missing(
              gaps.length == 1
                  ? gaps.single.label(type)
                  : '${_count(gaps.fold(0, (sum, gap) => sum + gap.count), manga)} '
                        'are missing here',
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
              title: units.length == 1
                  ? '1 ${manga ? 'chapter' : 'episode'} is hidden'
                  : '${_count(units.length, manga)} are hidden',
              message:
                  'Your filter for this title is '
                  '“${view.filterLabel(type)}”, and none of them fits.',
              action: OutlinedButton(
                onPressed: showAll,
                child: Text(manga ? 'Show all chapters' : 'Show all episodes'),
              ),
            ),
          )
        else if (view.layout != UnitLayout.grid)
          UnitBlocks(
            key: ValueKey((view.sort, view.newestFirst)),
            items: rows,
            size: 50,
            isCurrent: (row) => row is UnitItem && row.unit == current,
            label: (rows) => spanOf(type, [
              for (final row in rows)
                if (row case UnitItem(:final unit)) unit,
            ]),
            sliver: (rows) => SliverList.builder(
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
                    view: view,
                    note: manga ? EpisodeNote.nothing : notes.of(unit),
                    cover: details.entry.cover,
                  ),
                  final MissingUnits gap => _Missing(gap.label(type)),
                },
              ),
            ),
          )
        else
          UnitBlocks(
            key: ValueKey((view.sort, view.newestFirst)),
            items: shown,
            size: 100,
            isCurrent: (unit) => unit == current,
            label: (units) => spanOf(type, units),
            sliver: (units) => SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 74,
                  mainAxisExtent: 56,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: units.length,
                itemBuilder: (context, index) {
                  final unit = units[index];
                  return _UnitNumber(
                    actionsOf(unit),
                    unit.number ?? details.units.indexOf(unit) + 1,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// "1 chapter" or "12 episodes".
String _count(int count, bool manga) =>
    '$count ${manga ? 'chapter' : 'episode'}${count == 1 ? '' : 's'}';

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
  const _UnitCard(
    this.actions, {
    required this.view,
    required this.note,
    this.cover,
    this.kind,
  });

  final EpisodeNote note;

  /// For an episode without a picture of its own.
  final RemoteFile? cover;

  final UnitView view;

  /// Such as "Filler".
  final String? kind;

  final UnitActions actions;

  @override
  Widget build(BuildContext context) {
    final UnitActions(:key, :unit, :progress, :completed, :finished) = actions;
    final colors = Theme.of(context).colorScheme;
    final date = view.dates ? unit.publishedAt ?? note.airedOn : null;
    final compact = view.layout == UnitLayout.compact;
    final pictured =
        view.pictures && view.layout == UnitLayout.list && !note.isEmpty;
    final subtitle = [
      if (date != null) formatDay(context, date.toLocal()),
      ?kind,
      if (!pictured && note.length != null) '${note.length!.inMinutes} min',
      if (finished)
        completed ? 'finished' : 'finished on your list'
      else if (progress != null)
        progressLabel(key.type, progress),
    ].join(compact ? ' · ' : ', ');

    final title = Text.rich(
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
          TextSpan(text: unitName(key.type, unit, view, note)),
        ],
      ),
      maxLines: compact
          ? 1
          : pictured
          ? 2
          : null,
      overflow: compact || pictured ? TextOverflow.ellipsis : null,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: !finished
            ? null
            : pictured
            ? colors.onSurfaceVariant
            : colors.outline,
      ),
    );
    final buttons = [
      if (key.sourceId != localSourceId)
        DownloadButton(
          actions.download,
          onStart: () => actions.startDownload(context),
        ),
      IconButton(
        tooltip: finished
            ? actions.canToggleFinished
                  ? 'Mark as not finished'
                  : 'Finished on your list'
            : 'Mark as finished',
        icon: Icon(
          finished
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color: completed ? colors.primary : colors.outline,
        ),
        onPressed: actions.canToggleFinished
            ? () => actions.perform(context, UnitSwipe.finished)
            : null,
      ),
    ];
    void open() => context.push(Routes.unit(key, unit.id));

    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, compact ? 6 : 10),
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
                  child: pictured
                      ? InkWell(
                          onTap: open,
                          onLongPress: () => actions.showMenu(context),
                          child: _Pictured(
                            note,
                            image: note.image ?? cover,
                            unitTitle: unit.title,
                            title: title,
                            subtitle: subtitle,
                            finished: finished,
                            buttons: buttons,
                          ),
                        )
                      : ListTile(
                          contentPadding: const EdgeInsets.only(
                            left: 20,
                            right: 8,
                          ),
                          minTileHeight: compact ? 44 : 70,
                          minVerticalPadding: compact ? 2 : null,
                          dense: compact,
                          visualDensity: compact ? VisualDensity.compact : null,
                          title: title,
                          subtitle: subtitle.isEmpty
                              ? null
                              : Text(
                                  subtitle,
                                  maxLines: compact ? 1 : null,
                                  style: finished
                                      ? TextStyle(color: colors.outline)
                                      : null,
                                ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: buttons,
                          ),
                          onTap: open,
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

/// An episode with its picture and what happens in it.
class _Pictured extends StatelessWidget {
  const _Pictured(
    this.note, {
    required this.image,
    required this.unitTitle,
    required this.title,
    required this.subtitle,
    required this.finished,
    required this.buttons,
  });

  final EpisodeNote note;
  final RemoteFile? image;
  final String unitTitle;
  final Widget title;
  final String subtitle;
  final bool finished;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final faint = finished
        ? colors.onSurfaceVariant.withValues(alpha: .7)
        : colors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              Opacity(
                opacity: finished ? .55 : 1,
                child: _Picture(image, note.length, unitTitle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    title,
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: faint),
                      ),
                  ],
                ),
              ),
              Column(children: buttons),
            ],
          ),
          if (note.description case final text?)
            Padding(
              padding: const EdgeInsets.only(left: 2, right: 10),
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: faint, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture(this.image, this.length, this.title);

  final RemoteFile? image;
  final Duration? length;
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 128,
    child: Stack(
      children: [
        CoverImage(cover: image, title: title, radius: 14, shape: 16 / 9),
        if (length case final length?)
          Positioned(
            right: 5,
            bottom: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .7),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  '${length.inMinutes} min',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// "Chapter 5", or the whole name that the source or [note] gives it.
String unitName(
  MediaType type,
  MediaUnit unit,
  UnitView view, [
  EpisodeNote note = EpisodeNote.nothing,
]) => switch (unit.number) {
  final number? when !view.names =>
    '${type == MediaType.manga ? 'Chapter' : 'Episode'} '
        '${plainNumber(number)}',
  _ => episodeName(unit, note),
};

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
