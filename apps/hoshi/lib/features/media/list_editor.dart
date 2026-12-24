import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/accounts.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../accounts/sign_in_sheet.dart';

IconData statusIcon(ListStatus? status) => switch (status) {
  null => Icons.add_rounded,
  ListStatus.current => Icons.play_circle_rounded,
  ListStatus.planning => Icons.bookmark_rounded,
  ListStatus.completed => Icons.check_circle_rounded,
  ListStatus.paused => Icons.pause_circle_rounded,
  ListStatus.dropped => Icons.cancel_rounded,
  ListStatus.repeating => Icons.replay_circle_filled_rounded,
};

/// Changes a title's place on the person's list, after asking them to sign in
/// if they have not yet.
Future<void> editListEntry(
  BuildContext context,
  WidgetRef ref,
  CatalogMedia media,
  String title,
) async {
  final tracker = ref.read(mainTrackerProvider);
  if (await ref.read(signInProvider(tracker.id).future) == null) {
    if (context.mounted) await showSignIn(context, tracker);
    return;
  }
  if (!context.mounted) return;
  final message = await showFloatingSheet<String>(
    context,
    title: title,
    builder: (_) => _Editor(media),
  );
  if (message != null && context.mounted) showMessage(context, message);
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.media);

  final CatalogMedia media;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final MediaType _type = widget.media.type;
  late final _entry = ref.read(
    listEntryProvider((type: _type, id: widget.media.ids.anilist)),
  );
  late var _status = _entry?.status ?? ListStatus.planning;
  late var _progress = _entry?.progress ?? 0;
  late var _score = _entry?.score ?? 0;
  String? _error;
  var _busy = false;

  int get _last => widget.media.unitCount ?? 100000;

  void _setProgress(int value) => setState(() {
    _progress = value.clamp(0, _last);
    if (_progress == widget.media.unitCount) {
      _status = ListStatus.completed;
    } else if (_progress > 0 && _status == ListStatus.planning) {
      _status = ListStatus.current;
    }
  });

  void _setStatus(ListStatus status) => setState(() {
    _status = status;
    final total = widget.media.unitCount;
    if (status == ListStatus.completed && total != null) _progress = total;
  });

  Future<void> _run(
    String message,
    Future<void> Function(MyListNotifier list) action,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(ref.read(myListProvider(_type).notifier));
      HapticFeedback.lightImpact().ignore();
      if (mounted) Navigator.pop(context, message);
    } on TrackerException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fonts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final entry = _entry;
    final total = widget.media.unitCount;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in ListStatus.values)
                ChoiceChip(
                  avatar: Icon(
                    statusIcon(status),
                    size: 18,
                    color: status == _status
                        ? colors.surface
                        : colors.onSurfaceVariant,
                  ),
                  label: Text(status.label(_type)),
                  showCheckmark: false,
                  selected: status == _status,
                  onSelected: (_) => _setStatus(status),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  _type == MediaType.anime ? 'Episodes' : 'Chapters',
                  style: fonts.titleMedium,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'One less',
                icon: const Icon(Icons.remove_rounded),
                onPressed: _progress == 0
                    ? null
                    : () => _setProgress(_progress - 1),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 84),
                alignment: Alignment.center,
                child: Text(
                  total == null ? '$_progress' : '$_progress of $total',
                  style: fonts.titleMedium,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'One more',
                icon: const Icon(Icons.add_rounded),
                onPressed: _progress >= _last
                    ? null
                    : () => _setProgress(_progress + 1),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text('Score', style: fonts.titleMedium),
              const Spacer(),
              Text(
                _score == 0 ? 'None' : (_score / 10).toStringAsFixed(1),
                style: fonts.titleMedium?.copyWith(color: colors.primary),
              ),
            ],
          ),
          Slider(
            value: _score.toDouble(),
            max: 100,
            divisions: 20,
            label: _score == 0 ? 'None' : (_score / 10).toStringAsFixed(1),
            onChanged: (value) => setState(() => _score = value.round()),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: colors.error)),
            ),
          const SizedBox(height: 8),
          Row(
            spacing: 10,
            children: [
              if (entry != null)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          'Removed from your list',
                          (list) => list.remove(ListItem(widget.media, entry)),
                        ),
                  child: const Text('Remove'),
                ),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          'Your list is up to date',
                          (list) => list.save(
                            widget.media,
                            status: _status,
                            progress: _progress,
                            score: _score,
                          ),
                        ),
                  child: Text(entry == null ? 'Add to my list' : 'Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
