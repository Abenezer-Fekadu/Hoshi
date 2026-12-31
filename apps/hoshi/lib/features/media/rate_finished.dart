import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/accounts.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/finished_titles.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';

/// Asks how [finished] was, and whether it is completed if the list does not
/// say so already.
Future<void> showRateFinished(
  BuildContext context,
  WidgetRef ref,
  FinishedTitle finished,
) async {
  final list = await ref.read(myListProvider(finished.type).future);
  final item = list
      ?.where((item) => item.media.ids.anilist == finished.id)
      .firstOrNull;
  if (item == null || !context.mounted) return;
  final message = await showFloatingSheet<String>(
    context,
    title: ref.read(titleOfProvider)(item.media),
    subtitle: finished.type == MediaType.manga
        ? 'That was the last chapter'
        : 'That was the last episode',
    icon: Icons.star_rounded,
    cover: item.media.cover,
    builder: (_) => _Rate(item),
  );
  if (message != null && context.mounted) showMessage(context, message);
}

class _Rate extends ConsumerStatefulWidget {
  const _Rate(this.item);

  final ListItem item;

  @override
  ConsumerState<_Rate> createState() => _RateState();
}

class _RateState extends ConsumerState<_Rate> {
  late var _score = widget.item.entry.score;
  var _busy = false;

  bool get _isCompleted => widget.item.entry.status == ListStatus.completed;

  Future<void> _save() async {
    final ListItem(:media, :entry) = widget.item;
    setState(() => _busy = true);
    try {
      await ref
          .read(myListProvider(media.type).notifier)
          .save(
            media,
            ListChange(
              status: _isCompleted ? null : ListStatus.completed,
              score: _score == entry.score ? null : _score,
              // One more time through, which nothing else has counted yet.
              repeats: entry.status == ListStatus.repeating
                  ? entry.repeats + 1
                  : null,
              finishedOn: !_isCompleted && entry.finishedOn == null
                  ? (date: DateTime.now())
                  : null,
            ),
          );
      if (!mounted) return;
      Navigator.pop(
        context,
        _isCompleted ? 'Score saved' : 'Moved to completed',
      );
    } on TrackerException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = ref.watch(mainTrackerProvider).scoreSteps;
    final shown = _score == 0 ? 'No score' : (_score / 10).toStringAsFixed(1);
    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: _busy || _isCompleted && _score == 0 ? null : _save,
          child: Text(_isCompleted ? 'Save the score' : 'Completed'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('How was it?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            shown,
            style: theme.textTheme.displaySmall?.copyWith(
              color: _score == 0
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.primary,
            ),
          ),
          Slider(
            value: _score.toDouble(),
            max: 100,
            divisions: steps,
            label: shown,
            onChanged: _busy
                ? null
                : (value) => setState(() => _score = value.round()),
          ),
        ],
      ),
    );
  }
}
