import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/database/database.dart';
import '../../core/downloads/downloads.dart';
import '../../core/haptics.dart';
import '../../core/library_repository.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/progress_sync.dart';
import '../../core/tracking/tracked.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../downloads/start_downloads.dart';

/// Everything that can be done with one episode or chapter without opening it.
class UnitActions {
  const UnitActions(
    this.ref,
    this.key,
    this.details,
    this.unit, {
    required this.progress,
    required this.bookmarked,
    required this.download,
    required this.tracked,
    required this.link,
  });

  final WidgetRef ref;
  final TitleKey key;
  final MediaDetails details;
  final MediaUnit unit;
  final UnitProgress? progress;
  final bool bookmarked;
  final Download? download;
  final Tracked tracked;

  /// The catalogue title that this is, if known.
  final TitleLink? link;

  bool get completed => progress?.completed ?? false;
  bool get finished => isFinished(unit, progress, tracked);

  /// The number that lists count by. Chapter 10.5 is not one more than 10.
  int? get _counted => switch (unit.number) {
    final number? when number >= 1 && number == number.floor() =>
      number.floor(),
    _ => null,
  };

  /// Whether the person's list says so too, and can be set back.
  bool get _isOnList {
    final link = this.link;
    return link != null &&
        _counted != null &&
        _counted! <= tracked.units &&
        ref.read(progressSyncProvider).mayTakeBack(link);
  }

  bool get canToggleFinished => completed || !finished || _isOnList;
  bool get canDownload => key.sourceId != localSourceId && download == null;

  Future<void> toggleBookmark() => ref
      .read(libraryRepositoryProvider)
      .setBookmark(key, details.entry, unit.id, !bookmarked);

  Future<void> toggleFinished(BuildContext context) => finished
      ? _takeBack(context)
      : ref
            .read(libraryRepositoryProvider)
            .saveProgress(
              key: key,
              entry: details.entry,
              unit: unit,
              position: progress?.total ?? 0,
              total: progress?.total ?? 0,
              completed: true,
              asked: true,
            );

  Future<void> _takeBack(BuildContext context) async {
    final library = ref.read(libraryRepositoryProvider);
    final sync = ref.read(progressSyncProvider);
    final number = _counted;
    if (number == null) return library.clearUnitProgress(key, [unit.id]);
    // A list only knows how far somebody is, not which ones they left out.
    final several = _isOnList && number < tracked.units;
    if (several) {
      final manga = key.type == MediaType.manga;
      final word = manga ? 'chapter' : 'episode';
      final agreed = await confirm(
        context,
        title: number == 1 ? 'Start over?' : 'Go back to $word ${number - 1}?',
        message:
            'Your list only knows how far you are, which is $word '
            '${tracked.units}. So ${manga ? 'chapters' : 'episodes'} $number '
            'to ${tracked.units} will all be unfinished.',
        action: 'Go back',
        icon: Icons.remove_done_rounded,
      );
      if (!agreed) return;
    }
    await library.clearUnitProgress(key, [
      unit.id,
      for (final other in details.units)
        // Other versions of the same one as well.
        if (other.number case final at?
            when at == number || (several && at > number))
          other.id,
    ]);
    await sync.takeBack(key, number, seen: tracked.units);
  }

  Future<void> startDownload(BuildContext context) =>
      startDownloads(context, ref, key, details.entry, [unit]);

  bool allows(UnitSwipe swipe) => switch (swipe) {
    UnitSwipe.nothing => false,
    UnitSwipe.bookmark => true,
    UnitSwipe.finished => canToggleFinished,
    UnitSwipe.download => canDownload,
  };

  (IconData, String) describe(UnitSwipe swipe) => switch (swipe) {
    UnitSwipe.nothing => (Icons.block_rounded, ''),
    UnitSwipe.bookmark =>
      bookmarked
          ? (Icons.bookmark_remove_rounded, 'Remove bookmark')
          : (Icons.bookmark_add_rounded, 'Bookmark'),
    UnitSwipe.finished =>
      finished
          ? (Icons.remove_done_rounded, 'Not finished')
          : (Icons.check_circle_rounded, 'Finished'),
    UnitSwipe.download => (Icons.download_rounded, 'Download'),
  };

  Future<void> perform(BuildContext context, UnitSwipe swipe) =>
      switch (swipe) {
        UnitSwipe.nothing => Future.value(),
        UnitSwipe.bookmark => toggleBookmark(),
        UnitSwipe.finished => toggleFinished(context),
        UnitSwipe.download => startDownload(context),
      };

  /// The same as a menu, for a long press.
  Future<void> showMenu(BuildContext page) async {
    final before = details.units
        .takeWhile((other) => other.id != unit.id)
        .toList();
    final from = details.units.skip(before.length).take(5).toList();
    final word = key.type == MediaType.manga ? 'chapter' : 'episode';
    final chosen = await showFloatingSheet<Future<void> Function()>(
      page,
      title: unit.title,
      subtitle: details.entry.title,
      icon: key.type == MediaType.manga
          ? Icons.menu_book_rounded
          : Icons.play_arrow_rounded,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          for (final swipe in UnitSwipe.values)
            if (allows(swipe))
              ListTile(
                leading: Icon(describe(swipe).$1),
                title: Text(switch (swipe) {
                  UnitSwipe.finished =>
                    finished ? 'Mark as not finished' : 'Mark as finished',
                  _ => describe(swipe).$2,
                }),
                onTap: () => Navigator.pop(context, () => perform(page, swipe)),
              ),
          if (download case final row?)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: Text(
                row.state == DownloadState.done
                    ? 'Delete the download'
                    : 'Do not download',
              ),
              onTap: () => Navigator.pop(
                context,
                () => ref.read(downloadServiceProvider).remove([row]),
              ),
            ),
          if (key.sourceId != localSourceId && from.length > 1)
            ListTile(
              leading: const Icon(Icons.downloading_rounded),
              title: const Text('Download from here'),
              subtitle: Text('This $word and the ${from.length - 1} after it'),
              onTap: () => Navigator.pop(
                context,
                () => startDownloads(page, ref, key, details.entry, from),
              ),
            ),
          if (before.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.done_all_rounded),
              title: const Text('Mark all before it as finished'),
              subtitle: Text(
                '${before.length} $word${before.length == 1 ? '' : 's'}',
              ),
              onTap: () => Navigator.pop(
                context,
                () => ref
                    .read(libraryRepositoryProvider)
                    .finishAll(key, details.entry, before),
              ),
            ),
        ],
      ),
    );
    try {
      await chosen?.call();
    } on Object catch (error) {
      if (page.mounted) showMessage(page, errorMessage(error));
    }
  }
}

/// Lets a card be pushed to either side. It comes back by itself, because
/// nothing leaves the list.
class SwipeUnit extends ConsumerWidget {
  const SwipeUnit(this.actions, {super.key, required this.child});

  final UnitActions actions;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final right = ref.setting(Settings.swipeRight);
    final left = ref.setting(Settings.swipeLeft);
    final toRight = actions.allows(right);
    final toLeft = actions.allows(left);

    Widget behind(UnitSwipe swipe, Alignment side) {
      final (icon, label) = actions.describe(swipe);
      final atRight = side == Alignment.centerRight;
      final parts = [
        Icon(icon, color: colors.onPrimary),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ];
      return ColoredBox(
        color: colors.primary,
        child: Align(
          alignment: side,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: atRight ? parts.reversed.toList() : parts,
            ),
          ),
        ),
      );
    }

    return Dismissible(
      key: ValueKey(actions.unit.id),
      direction: toRight && toLeft
          ? DismissDirection.horizontal
          : toRight
          ? DismissDirection.startToEnd
          : toLeft
          ? DismissDirection.endToStart
          : DismissDirection.none,
      dismissThresholds: const {
        DismissDirection.startToEnd: .28,
        DismissDirection.endToStart: .28,
      },
      background: behind(
        toRight ? right : left,
        toRight ? Alignment.centerLeft : Alignment.centerRight,
      ),
      secondaryBackground: toRight && toLeft
          ? behind(left, Alignment.centerRight)
          : null,
      confirmDismiss: (direction) async {
        Haptics.hold();
        final swipe = direction == DismissDirection.startToEnd ? right : left;
        try {
          await actions.perform(context, swipe);
        } on Object catch (error) {
          if (context.mounted) showMessage(context, errorMessage(error));
        }
        return false;
      },
      child: child,
    );
  }
}
