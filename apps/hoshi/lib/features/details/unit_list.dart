import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/library_repository.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../downloads/download_button.dart';
import '../history/history_page.dart' show progressLabel;
import 'next_unit.dart';

/// The episodes or chapters of a title, as a sliver.
class UnitList extends ConsumerWidget {
  const UnitList(this.titleKey, this.details, {super.key, this.tracked = 0});

  final TitleKey titleKey;
  final MediaDetails details;

  /// How many are finished according to the person's list.
  final int tracked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = titleKey.type;
    final manga = type == MediaType.manga;
    final units = details.units;
    final layout = ref.setting(Settings.layout(type));
    final progress =
        ref.watch(progressProvider(titleKey)).value ??
        const <String, UnitProgress>{};
    final downloads =
        ref.watch(titleDownloadsProvider(titleKey)).value ??
        const <String, Download>{};
    final list = layout == UnitLayout.list;

    void download({int? most}) {
      final wanted = [
        for (final unit in units)
          if (!isFinished(unit, progress[unit.id], tracked) &&
              !downloads.containsKey(unit.id))
            unit,
      ].take(most ?? units.length).toList();
      showMessage(
        context,
        wanted.isEmpty
            ? 'There is nothing left to download'
            : 'Downloading ${wanted.length} '
                  '${manga ? 'chapter' : 'episode'}'
                  '${wanted.length == 1 ? '' : 's'}',
      );
      ref
          .read(downloadServiceProvider)
          .add(titleKey, details.entry, wanted)
          .ignore();
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionTitle(
            manga ? 'Chapters' : 'Episodes',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (units.isNotEmpty && titleKey.sourceId != localSourceId)
                  PopupMenuButton<int?>(
                    tooltip: 'Download several',
                    icon: const Icon(Icons.download_rounded),
                    onSelected: (most) =>
                        download(most: most == 0 ? null : most),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 1, child: Text('Download the next')),
                      PopupMenuItem(
                        value: 5,
                        child: Text('Download the next 5'),
                      ),
                      PopupMenuItem(
                        value: 0,
                        child: Text('Download all unfinished'),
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
        if (units.isEmpty)
          SliverToBoxAdapter(
            child: MessageView(
              icon: manga ? Icons.menu_book_rounded : Icons.movie_rounded,
              title: manga ? 'No chapters yet' : 'No episodes yet',
            ),
          )
        else if (list)
          SliverList.builder(
            itemCount: units.length,
            itemBuilder: (context, index) => Entrance(
              index: index < 10 ? index : 0,
              child: _UnitCard(
                titleKey,
                details,
                units[index],
                progress[units[index].id],
                tracked,
                downloads[units[index].id],
              ),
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
              itemCount: units.length,
              itemBuilder: (context, index) => _UnitNumber(
                titleKey,
                units[index],
                units[index].number ?? index + 1,
                progress[units[index].id],
                tracked,
              ),
            ),
          ),
      ],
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
class _UnitCard extends ConsumerWidget {
  const _UnitCard(
    this.titleKey,
    this.details,
    this.unit,
    this.progress,
    this.tracked,
    this.download,
  );

  final TitleKey titleKey;
  final MediaDetails details;
  final MediaUnit unit;
  final UnitProgress? progress;
  final int tracked;
  final Download? download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final completed = progress?.completed ?? false;
    final finished = isFinished(unit, progress, tracked);
    final date = unit.publishedAt;
    final subtitle = [
      if (date != null) MaterialLocalizations.of(context).formatShortDate(date),
      if (finished)
        'finished'
      else if (progress != null)
        progressLabel(titleKey.type, progress!),
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: Stack(
          children: [
            _Fill(_filled(progress, finished)),
            // Its own surface, so that the ripple is drawn over the filling.
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: const EdgeInsets.only(left: 20, right: 8),
                minTileHeight: 70,
                title: Text(
                  unit.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: finished ? colors.onSurfaceVariant : null,
                  ),
                ),
                subtitle: subtitle.isEmpty ? null : Text(subtitle),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (titleKey.sourceId != localSourceId)
                      DownloadButton(
                        download,
                        onStart: () => ref.read(downloadServiceProvider).add(
                          titleKey,
                          details.entry,
                          [unit],
                        ),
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
                        color: finished ? colors.primary : colors.outline,
                      ),
                      onPressed: finished && !completed
                          ? null
                          : () => _toggle(ref, completed),
                    ),
                  ],
                ),
                onTap: () => context.push(Routes.unit(titleKey, unit.id)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggle(WidgetRef ref, bool completed) {
    final library = ref.read(libraryRepositoryProvider);
    completed
        ? library.clearUnitProgress(titleKey, unit.id)
        : library.saveProgress(
            key: titleKey,
            entry: details.entry,
            unit: unit,
            position: progress?.total ?? 0,
            total: progress?.total ?? 0,
            completed: true,
            asked: true,
          );
  }
}

/// Just the number, for long series.
class _UnitNumber extends StatelessWidget {
  const _UnitNumber(
    this.titleKey,
    this.unit,
    this.number,
    this.progress,
    this.tracked,
  );

  final TitleKey titleKey;
  final MediaUnit unit;
  final num number;
  final UnitProgress? progress;
  final int tracked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final finished = isFinished(unit, progress, tracked);
    return Pressable(
      onTap: () => context.push(Routes.unit(titleKey, unit.id)),
      label: finished ? '${unit.title}, finished' : unit.title,
      radius: 18,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: finished
                  ? colors.secondaryContainer
                  : colors.surfaceContainerHigh,
            ),
            _Fill(_filled(progress, finished)),
            Center(
              child: Text(
                number == number.roundToDouble()
                    ? '${number.round()}'
                    : '$number',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: finished ? colors.primary : null),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
