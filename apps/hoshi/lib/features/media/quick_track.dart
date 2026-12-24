import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/my_list.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import 'list_editor.dart';

/// Whether one more episode or chapter can be counted on [item].
bool canCountUp(ListItem item) =>
    item.entry.status != ListStatus.completed && _next(item) != null;

ListChange? _next(ListItem item) => advance(
  (entry: item.entry, unitCount: item.media.unitCount),
  item.entry.progress + 1,
  today: DateTime.now(),
);

/// Counts one more episode or chapter, wherever it was watched or read.
Future<void> countUp(BuildContext context, WidgetRef ref, ListItem item) async {
  final change = _next(item);
  if (change == null) return;
  HapticFeedback.lightImpact().ignore();
  final before = item.entry;
  // The tile may be gone by the time "Undo" is pressed, so keep the list.
  final list = ref.read(myListProvider(item.media.type).notifier);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await list.save(item.media, change);
    if (!messenger.mounted) return;
    showMessageOn(
      messenger,
      change.status == ListStatus.completed
          ? 'Completed'
          : '${unitName(item.media.type)} ${change.progress} done',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => list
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
            }),
      ),
    );
  } on TrackerException catch (error) {
    if (messenger.mounted) showMessageOn(messenger, error.message);
  }
}

String unitName(MediaType type) =>
    type == MediaType.anime ? 'Episode' : 'Chapter';

/// The small button on a poster.
class CountUpButton extends ConsumerStatefulWidget {
  const CountUpButton(this.item, {super.key});

  final ListItem item;

  @override
  ConsumerState<CountUpButton> createState() => _CountUpButtonState();
}

class _CountUpButtonState extends ConsumerState<CountUpButton> {
  var _busy = false;

  Future<void> _tap() async {
    if (_busy) return;
    setState(() => _busy = true);
    await countUp(context, ref, widget.item);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.item.entry;
    final label =
        '${unitName(widget.item.media.type)} ${entry.progress + 1} done';
    return Tooltip(
      message: label,
      child: Pressable(
        label: label,
        onTap: _tap,
        radius: 22,
        // Larger than it looks, to be easy to hit.
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Color(0xD90B0D12),
                shape: BoxShape.circle,
              ),
              child: _busy
                  ? const Padding(
                      padding: EdgeInsets.all(9),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.add_rounded,
                      size: 20,
                      color: Colors.white,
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
    final total = media.unitCount;
    final next = _next(widget.item);
    final unit = unitName(media.type).toLowerCase();
    final facts = [
      if (total != null)
        '${entry.progress} of $total ${unit}s'
      else
        '${entry.progress} $unit${entry.progress == 1 ? '' : 's'}',
      if (entry.volumes > 0) 'volume ${entry.volumes}',
      if (entry.score > 0) 'scored ${(entry.score / 10).toStringAsFixed(1)}',
    ];
    return Pressable(
      label: 'Change your list entry',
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
                        Text(
                          facts.join(', '),
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (next != null)
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : _tap,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(
                        '${media.type == MediaType.anime ? 'Ep.' : 'Ch.'} '
                        '${next.progress}',
                      ),
                    )
                  else
                    const Icon(Icons.edit_rounded, size: 20),
                ],
              ),
            ),
            if (total != null && total > 0)
              TweenAnimationBuilder(
                tween: Tween(end: (entry.progress / total).clamp(0.0, 1.0)),
                duration: Motion.of(context, Motion.glide),
                curve: Motion.settle,
                builder: (_, value, _) =>
                    LinearProgressIndicator(value: value, minHeight: 4),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _tap() async {
    setState(() => _busy = true);
    await countUp(context, ref, widget.item);
    if (mounted) setState(() => _busy = false);
  }
}
