import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/haptics.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/finished_titles.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import 'list_editor.dart';
import 'release_progress.dart';

/// Whether one more episode or chapter can be counted on [item].
bool canCountUp(ListItem item) =>
    item.entry.status != ListStatus.completed && _next(item, true) != null;

ListChange? _next(ListItem item, bool completes) {
  final now = DateTime.now();
  final number = item.entry.progress + 1;
  final last = item.media.lastAt(now);
  // Nobody can have seen what is not out yet.
  if (last != null && number > last) return null;
  return advance(
    (entry: item.entry, unitCount: item.media.unitCount),
    number,
    today: now,
    completes: completes,
  );
}

/// Counts one more episode or chapter, wherever it was watched or read.
/// Waits for [first], if given, so that a tick can be seen before the title
/// moves to another place in the list.
Future<void> countUp(
  BuildContext context,
  WidgetRef ref,
  ListItem item, {
  Future<void>? first,
}) async {
  final change = _next(
    item,
    ref.read(preferencesProvider).get(Settings.completeAlone),
  );
  if (change == null) return;
  Haptics.done();
  final before = item.entry;
  // The tile may be gone by the time "Undo" is pressed, so keep the list.
  final list = ref.read(myListProvider(item.media.type).notifier);
  final finished = ref.read(finishedTitleProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  await first;
  try {
    final id = item.media.ids.anilist;
    await list.save(item.media, change);
    finished.reached(
      (type: item.media.type, id: id),
      ListEntry(
        id: before.id,
        status: change.status ?? before.status,
        progress: change.progress ?? before.progress,
        score: before.score,
      ),
      item.media.unitCount,
    );
    if (!messenger.mounted) return;
    showMessageOn(
      messenger,
      change.status == ListStatus.completed
          ? movedTo(ListStatus.completed, item.media.type)
          : '${unitName(item.media.type)} ${change.progress} marked as '
                '${_doneWord(item.media.type)}',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          finished.withdraw(id);
          list
              .save(
                item.media,
                ListChange(
                  status: before.status,
                  progress: before.progress,
                  repeats: before.repeats,
                  startedOn: change.startedOn == null ? null : (date: null),
                  finishedOn: change.finishedOn == null ? null : (date: null),
                ),
              )
              .catchError((Object error) {
                if (messenger.mounted) {
                  showMessageOn(messenger, errorMessage(error));
                }
              });
        },
      ),
    );
  } on TrackerException catch (error) {
    if (messenger.mounted) showMessageOn(messenger, error.message);
  }
}

String unitName(MediaType type) =>
    type == MediaType.anime ? 'Episode' : 'Chapter';

/// "Mark episode 5 as watched"
String _markLabel(MediaType type, int number) =>
    'Mark ${unitName(type).toLowerCase()} $number as ${_doneWord(type)}';

String _doneWord(MediaType type) =>
    type == MediaType.anime ? 'watched' : 'read';

/// The button on a poster: an empty tick next to the episode or chapter that
/// comes next. Tapping it ticks that one off.
class CountUpButton extends ConsumerStatefulWidget {
  const CountUpButton(this.item, {super.key});

  final ListItem item;

  @override
  ConsumerState<CountUpButton> createState() => _CountUpButtonState();
}

class _CountUpButtonState extends ConsumerState<CountUpButton> {
  /// The one being ticked off, shown until the next one takes its place.
  int? _ticked;

  Future<void> _tap() async {
    if (_ticked != null) return;
    setState(() => _ticked = widget.item.entry.progress + 1);
    await countUp(
      context,
      ref,
      widget.item,
      first: Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    if (mounted) setState(() => _ticked = null);
  }

  @override
  Widget build(BuildContext context) {
    final ListItem(:media, :entry) = widget.item;
    final number = _ticked ?? entry.progress + 1;
    final label = _markLabel(media.type, number);
    final colors = Theme.of(context).colorScheme;
    final done = _ticked != null;
    final ink = done ? colors.onPrimary : Colors.white;
    return Tooltip(
      message: label,
      child: Pressable(
        label: label,
        onTap: _tap,
        radius: 22,
        // Taller than it looks, to be easy to hit.
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.quick),
              height: 32,
              padding: const EdgeInsetsDirectional.only(start: 7, end: 11),
              decoration: BoxDecoration(
                color: done ? colors.primary : const Color(0xE60B0D12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: done ? colors.primary : const Color(0x66FFFFFF),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: ink,
                  ),
                  Flexible(
                    child: Text(
                      '${media.type == MediaType.anime ? 'Ep.' : 'Ch.'} '
                      '$number',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: ink, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How far the person is, on the title's own page. Needs no extension.
class TrackCard extends ConsumerStatefulWidget {
  const TrackCard(this.item, {super.key, required this.title});

  final ListItem item;
  final String title;

  @override
  ConsumerState<TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends ConsumerState<TrackCard> {
  var _busy = false;

  @override
  Widget build(BuildContext context) {
    final ListItem(:media, :entry) = widget.item;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final next = _next(widget.item, ref.setting(Settings.completeAlone));
    final progress = ReleaseProgress(media, entry.progress);
    final coming = progress.nextLine(context);
    final facts = [
      if (entry.volumes > 0) 'Volume ${entry.volumes}',
      if (entry.score > 0)
        '${entry.volumes > 0 ? 'scored' : 'Scored'} ${(entry.score / 10).toStringAsFixed(1)}',
    ];
    return Pressable(
      label:
          'Change your list entry: ${entry.status.label(media.type)}, '
          '${progress.description}',
      onTap: () => editListEntry(context, ref, media, widget.title),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
              child: Row(
                children: [
                  Icon(statusIcon(entry.status), color: colors.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.status.label(media.type),
                          style: theme.textTheme.titleMedium,
                        ),
                        if (facts.isNotEmpty)
                          Text(
                            facts.join(', '),
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_rounded, size: 20),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  ReleaseFigures(progress),
                  if (coming != null)
                    Text(
                      coming,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (progress.isAhead)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _setBack(progress),
                  icon: const Icon(Icons.undo_rounded, size: 20),
                  label: Text(
                    'Only ${progress.last} '
                    '${progress.last == 1 ? 'is' : 'are'} out. '
                    'Set it to ${progress.last}',
                  ),
                ),
              ),
            if (next != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : _tap,
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: Text(_markLabel(media.type, entry.progress + 1)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Puts right what was set further than the title is out.
  Future<void> _setBack(ReleaseProgress progress) async {
    final ListItem(:media, :entry) = widget.item;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final status = progress.last == 0
          ? ListStatus.planning
          : ListStatus.current;
      final moves = entry.status == ListStatus.completed;
      await ref
          .read(myListProvider(media.type).notifier)
          .save(
            media,
            ListChange(
              status: moves ? status : null,
              progress: progress.last,
              finishedOn: entry.finishedOn == null ? null : (date: null),
            ),
          );
      if (messenger.mounted) {
        showMessageOn(
          messenger,
          moves ? movedTo(status, media.type) : 'Your list is up to date',
        );
      }
    } on TrackerException catch (error) {
      if (messenger.mounted) showMessageOn(messenger, error.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _tap() async {
    setState(() => _busy = true);
    await countUp(context, ref, widget.item);
    if (mounted) setState(() => _busy = false);
  }
}
