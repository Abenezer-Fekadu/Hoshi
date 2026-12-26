import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/haptics.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/favourites.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../favourites/favourite_button.dart';
import '../lists/list_picker.dart';
import 'release_progress.dart';

IconData statusIcon(ListStatus? status) => switch (status) {
  null => Icons.add_rounded,
  ListStatus.current => Icons.play_circle_rounded,
  ListStatus.planning => Icons.bookmark_rounded,
  ListStatus.completed => Icons.check_circle_rounded,
  ListStatus.paused => Icons.pause_circle_rounded,
  ListStatus.dropped => Icons.cancel_rounded,
  ListStatus.repeating => Icons.replay_circle_filled_rounded,
};

/// Told after a change that takes a title out of the list it was in.
String movedTo(ListStatus status, MediaType type) =>
    'Moved to ${status.label(type)}';

/// Changes a title's place on the person's list, after asking them to sign in
/// if they have not yet.
Future<void> editListEntry(
  BuildContext context,
  WidgetRef ref,
  CatalogMedia media,
  String title,
) async {
  final tracker = ref.read(mainTrackerProvider);
  final (key, kept) = keptMedia(media, title);
  if (await ref.read(signInProvider(tracker.id).future) == null) {
    if (context.mounted) {
      await showListPicker(context, key, kept, connect: tracker);
    }
    return;
  }
  if (!context.mounted) return;
  final message = await showFloatingSheet<String>(
    context,
    title: title,
    subtitle: 'Your ${tracker.name} list',
    icon: Icons.stars_rounded,
    cover: media.cover,
    builder: (_) =>
        _Editor(media, onOwnLists: () => showListPicker(context, key, kept)),
  );
  if (message != null && context.mounted) showMessage(context, message);
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.media, {required this.onOwnLists});

  final CatalogMedia media;
  final VoidCallback onOwnLists;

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
  late var _volumes = _entry?.volumes ?? 0;
  late var _score = _entry?.score ?? 0;
  late var _repeats = _entry?.repeats ?? 0;
  late var _startedOn = _entry?.startedOn;
  late var _finishedOn = _entry?.finishedOn;
  late var _private = _entry?.isPrivate ?? false;
  late final _notes = TextEditingController(text: _entry?.notes);
  String? _error;
  var _busy = false;

  static DateTime get _today => DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  ReleaseProgress get _release => ReleaseProgress(widget.media, _progress);

  void _setProgress(int value) => setState(() {
    _progress = value;
    final release = _release;
    if (_progress == widget.media.unitCount && release.isOut) {
      _complete();
    } else if (_status == ListStatus.completed && !release.isOut) {
      // It was completed too early.
      _status = _progress == 0 ? ListStatus.planning : ListStatus.current;
      _finishedOn = null;
    } else if (_progress > 0 && _status == ListStatus.planning) {
      _status = ListStatus.current;
      _startedOn ??= _today;
    }
  });

  void _setStatus(ListStatus status) => setState(() {
    if (status == ListStatus.completed) {
      _complete();
      return;
    }
    // Starting over begins at the beginning.
    if (status == ListStatus.repeating && _progress == widget.media.unitCount) {
      _progress = 0;
    }
    if (_status == ListStatus.completed && !_release.isOut) {
      if (_release.isAhead) _progress = _release.last!;
      _finishedOn = null;
    }
    _status = status;
    if (status == ListStatus.current) _startedOn ??= _today;
  });

  void _complete() {
    if (_status == ListStatus.repeating) _repeats++;
    _status = ListStatus.completed;
    _progress = widget.media.unitCount ?? _progress;
    _volumes = widget.media.volumeCount ?? _volumes;
    // Somebody adding what they saw long ago does not want today's date.
    if (_entry != null) _finishedOn ??= _today;
  }

  /// Only what is different, so that nothing changed elsewhere is undone.
  ListChange _change() {
    final before = _entry;
    T? changed<T>(T value, T? old) => value == old ? null : value;
    DateChange? date(DateTime? value, DateTime? old) =>
        value == old ? null : (date: value);
    return ListChange(
      status: changed(_status, before?.status),
      progress: changed(_progress, before?.progress ?? 0),
      volumes: changed(_volumes, before?.volumes ?? 0),
      score: changed(_score, before?.score ?? 0),
      repeats: changed(_repeats, before?.repeats ?? 0),
      startedOn: date(_startedOn, before?.startedOn),
      finishedOn: date(_finishedOn, before?.finishedOn),
      notes: changed(_notes.text.trim(), before?.notes ?? ''),
      isPrivate: changed(_private, before?.isPrivate ?? false),
    );
  }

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
      Haptics.done();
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

  /// Why the number ends where it does, or what it brings about.
  String? _explain(BuildContext context, ReleaseProgress release) {
    final unit = _type == MediaType.anime ? 'episode' : 'chapter';
    if (release.isAhead) {
      final last = release.last!;
      return 'Only $last ${last == 1 ? '$unit is' : '${unit}s are'} out so '
          'far. Go back to $last to have it under '
          '${ListStatus.current.label(_type)} again.';
    }
    if (_status == ListStatus.completed && _entry?.status != _status) {
      return 'That is all of it, so it moves to '
          '${ListStatus.completed.label(_type)}.';
    }
    return release.nextLine(context) ??
        (release.out == 0 ? 'Nothing of this is out yet.' : null);
  }

  String get _message => switch (_entry?.status) {
    null => 'Added to ${_status.label(_type)}',
    final before when before != _status => movedTo(_status, _type),
    _ => 'Your list is up to date',
  };

  @override
  Widget build(BuildContext context) {
    final fonts = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final entry = _entry;
    final tracker = ref.watch(mainTrackerProvider);
    final others = [
      for (final other in ref.watch(connectedTrackersProvider))
        if (other.id != tracker.id && !other.hasPrivateEntries) other.name,
    ];
    final anime = _type == MediaType.anime;
    final release = _release;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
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
                        // Not before the end is out.
                        onSelected:
                            status == ListStatus.completed && !release.isOut
                            ? null
                            : (_) => _setStatus(status),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                ReleaseFigures(release),
                const SizedBox(height: 10),
                if (_explain(context, release) case final text?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      text,
                      style: fonts.bodySmall?.copyWith(
                        color: release.isAhead
                            ? colors.error
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                NumberField(
                  label: anime ? 'Episodes' : 'Chapters',
                  value: _progress,
                  max: release.last,
                  onChanged: _setProgress,
                ),
                if (!anime)
                  NumberField(
                    label: 'Volumes',
                    value: _volumes,
                    max: widget.media.volumeCount,
                    onChanged: (value) => setState(() => _volumes = value),
                  ),
                const SizedBox(height: 12),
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
                  divisions: tracker.scoreSteps,
                  label: _score == 0
                      ? 'None'
                      : (_score / 10).toStringAsFixed(1),
                  onChanged: (value) => setState(() => _score = value.round()),
                ),
                const SizedBox(height: 6),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: _DateField(
                        label: 'Started',
                        value: _startedOn,
                        onChanged: (date) => setState(() => _startedOn = date),
                      ),
                    ),
                    Expanded(
                      child: _DateField(
                        label: 'Finished',
                        value: _finishedOn,
                        onChanged: (date) => setState(() => _finishedOn = date),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                NumberField(
                  label: anime ? 'Times rewatched' : 'Times reread',
                  value: _repeats,
                  onChanged: (value) => setState(() => _repeats = value),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notes,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                if (tracker.hasPrivateEntries)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Private'),
                    subtitle: Text(
                      others.isEmpty
                          ? 'Only you see this on your list'
                          : 'Only you see this on your list. Hoshi does not '
                                'send it to ${others.join(' or ')}',
                    ),
                    value: _private,
                    onChanged: (value) => setState(() => _private = value),
                  ),
                FavouriteRow(
                  favouriteMedia(_type, widget.media.ids.anilist),
                  name: ref.read(titleOfProvider)(widget.media),
                  cover: widget.media.cover,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Your own lists'),
                  subtitle: const Text('Kept on this device'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOwnLists,
                ),
              ],
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(_error!, style: TextStyle(color: colors.error)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
          child: Row(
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
                          _message,
                          (list) => list.save(widget.media, _change()),
                        ),
                  child: Text(entry == null ? 'Add to my list' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A number with buttons for one more and one less, that can be typed as well.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.max,
  });

  final String label;
  final int value;

  /// Null when there is no known end.
  final int? max;
  final ValueChanged<int> onChanged;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _text = TextEditingController(text: '${widget.value}');

  int get _last => widget.max ?? 99999;

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    // Not while it is being typed: an empty field means 0.
    if (widget.value != (int.tryParse(_text.text) ?? 0)) {
      _text.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final typed = int.tryParse(text) ?? 0;
    final value = typed.clamp(0, _last);
    if (typed != value) {
      _text.value = TextEditingValue(
        text: '$value',
        selection: TextSelection.collapsed(offset: '$value'.length),
      );
    }
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final fonts = Theme.of(context).textTheme;
    final value = widget.value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(widget.label, style: fonts.titleMedium)),
          IconButton.filledTonal(
            tooltip: '${widget.label}: one less',
            icon: const Icon(Icons.remove_rounded),
            onPressed: value == 0 ? null : () => widget.onChanged(value - 1),
          ),
          SizedBox(
            width: 64,
            child: Semantics(
              label: widget.label,
              child: TextField(
                controller: _text,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: fonts.titleMedium,
                decoration: const InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: UnderlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                ),
                onTap: () => _text.selection = TextSelection(
                  baseOffset: 0,
                  extentOffset: _text.text.length,
                ),
                onChanged: _typed,
              ),
            ),
          ),
          if (widget.max != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('of ${widget.max}'),
            ),
          IconButton.filledTonal(
            tooltip: '${widget.label}: one more',
            icon: const Icon(Icons.add_rounded),
            onPressed: value >= _last
                ? null
                : () => widget.onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: label,
      initialDate: value ?? now,
      firstDate: DateTime(1960),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (date != null) onChanged(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(context),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                    Text(
                      value == null
                          ? 'Not set'
                          : MaterialLocalizations.of(context)
                                .formatShortDate(value!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (value != null)
                IconButton(
                  tooltip: 'Clear the date',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => onChanged(null),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
