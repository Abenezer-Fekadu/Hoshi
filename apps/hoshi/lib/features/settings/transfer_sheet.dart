import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/list_transfer.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/remote_image.dart';

/// Lets the person decide what goes from one list to another. Null when they
/// changed their mind.
Future<TransferPlan?> chooseTransfer(BuildContext context, TransferPlan plan) =>
    showFloatingSheet<TransferPlan>(
      context,
      title: plan.source == null
          ? 'Import into ${plan.target.name}'
          : 'Copy to ${plan.target.name}',
      subtitle: plan.source == null
          ? 'From a file'
          : 'From ${plan.source!.name}',
      icon: Icons.move_down_rounded,
      builder: (_) => _TransferSheet(plan.all, plan: plan),
    );

/// The same for files.
Future<TransferChoices?> chooseExport(
  BuildContext context,
  Tracker source,
  List<TransferItem> items,
) => showFloatingSheet<TransferChoices>(
  context,
  title: 'Export to files',
  subtitle: 'From ${source.name}',
  icon: Icons.upload_file_rounded,
  builder: (_) => _TransferSheet(items),
);

class _TransferSheet extends StatefulWidget {
  const _TransferSheet(this.items, {this.plan});

  final List<TransferItem> items;

  /// Null when it goes to files.
  final TransferPlan? plan;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  var _choices = const TransferChoices();

  void _set(TransferChoices choices) => setState(() => _choices = choices);

  static Set<T> _with<T>(Set<T> set, T value, bool on) =>
      on ? {...set, value} : ({...set}..remove(value));

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final plan = widget.plan?.choosing(_choices);
    final types = {for (final item in items) item.type};
    final ofTypes = [
      for (final item in items)
        if (_choices.types.contains(item.type)) item,
    ];
    final statuses = {for (final item in ofTypes) item.from.status};
    final covered = items.where(_choices.covers).toList();
    final chosen = covered.where(_choices.takes).length;
    final kind = _choices.types.length == 1
        ? _choices.types.first
        : MediaType.anime;
    final exported = plan != null
        ? 0
        : _choices.types
              .map((t) => ListTransfer.fileOf(t, items, _choices))
              .fold(0, (sum, list) => sum + list.file.titles.length);
    final count = plan?.items.length ?? exported;

    // What the file cannot hold.
    final unknown = covered
        .where(
          (item) =>
              _choices.takes(item) &&
              item.media?.ids.mal == null &&
              (_choices.private || !item.from.isPrivate),
        )
        .length;

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
    );

    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: count == 0
              ? null
              : () => Navigator.pop<Object>(context, plan ?? _choices),
          child: Text(
            '${plan == null
                ? 'Save'
                : plan.source == null
                ? 'Import'
                : 'Copy'} ${countTitles(count)}',
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (types.length > 1)
            group('What', [
              for (final type in MediaType.values)
                FilterChip(
                  label: Text(
                    '${type == MediaType.anime ? 'Anime' : 'Manga'} '
                    '${items.where((item) => item.type == type).length}',
                  ),
                  selected: _choices.types.contains(type),
                  onSelected: (on) => _set(
                    _choices.copyWith(types: _with(_choices.types, type, on)),
                  ),
                ),
            ]),
          group('From these lists', [
            for (final status in ListStatus.values)
              if (statuses.contains(status))
                FilterChip(
                  label: Text(
                    '${status.label(kind)} '
                    '${ofTypes.where((i) => i.from.status == status).length}',
                  ),
                  selected: _choices.statuses.contains(status),
                  onSelected: (on) => _set(
                    _choices.copyWith(
                      statuses: _with(_choices.statuses, status, on),
                    ),
                  ),
                ),
          ]),
          group('With', [
            for (final (field, label) in const [
              (ListField.place, 'Status and progress'),
              (ListField.score, 'Scores'),
              (ListField.dates, 'Dates'),
              (ListField.repeats, 'Times seen again'),
              (ListField.notes, 'Notes'),
            ])
              FilterChip(
                label: Text(label),
                selected: _choices.fields.contains(field),
                // A file cannot be without it.
                onSelected: plan == null && field == ListField.place
                    ? null
                    : (on) => _set(
                        _choices.copyWith(
                          fields: _with(_choices.fields, field, on),
                        ),
                      ),
              ),
            if (plan == null && items.any((item) => item.from.isPrivate))
              FilterChip(
                label: const Text('Private titles'),
                selected: _choices.private,
                onSelected: (on) => _set(_choices.copyWith(private: on)),
              ),
          ]),
          if (plan != null && items.any((item) => item.to != null))
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'When a title is on both lists',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  PillSwitch(
                    options: {
                      for (final clash in Clash.values) clash: clash.label,
                    },
                    optionWidth: 122,
                    value: _choices.clash,
                    onChanged: (clash) => _set(_choices.copyWith(clash: clash)),
                  ),
                  const SizedBox(height: 8),
                  Text(switch (_choices.clash) {
                    Clash.further =>
                      'Only moves forward, and fills in what is empty.',
                    Clash.overwrite =>
                      'It becomes the same as in the other one, also where '
                          'that has less.',
                    Clash.skip => 'Only adds titles that are not there yet.',
                  }, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          Card(
            child: ListTile(
              title: Text(
                chosen == covered.length
                    ? 'All ${countTitles(chosen)}'
                    : '$chosen of ${countTitles(covered.length)}',
              ),
              subtitle: const Text('Choose them one by one'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: covered.isEmpty
                  ? null
                  : () async {
                      final without =
                          await showFloatingSheet<Set<(MediaType, int)>>(
                            context,
                            title: 'Which titles?',
                            icon: Icons.checklist_rounded,
                            builder: (_) => _TitlePicker(
                              covered,
                              _choices.without,
                              toTracker: plan != null,
                            ),
                          );
                      if (without != null) {
                        _set(_choices.copyWith(without: without));
                      }
                    },
            ),
          ),
          const SizedBox(height: 14),
          Text(
            plan == null
                ? [
                    if (unknown > 0)
                      '${countTitles(unknown)} that MyAnimeList does not have '
                          'cannot be in a file.',
                    _choices.types.length > 1
                        ? 'Anime and manga are saved as a file each, in the '
                              'format of MyAnimeList.'
                        : 'In the format of MyAnimeList, which most services '
                              'read.',
                  ].join('\n')
                : _summary(plan),
          ),
        ],
      ),
    );
  }

  static String _summary(TransferPlan plan) {
    final TransferPlan(:target, :added, :changed, :same) = plan;
    String are(int count) => count == 1 ? 'is' : 'are';
    return [
      [
        if (added > 0) 'Adds ${countTitles(added)}.',
        if (changed > 0) 'Changes ${countTitles(changed)}.',
        if (same > 0)
          '${countTitles(same)} need${same == 1 ? 's' : ''} nothing.',
      ].join(' '),
      if (plan.private > 0)
        '${countTitles(plan.private)} you keep private ${are(plan.private)} '
            'left out.',
      if (plan.unknown > 0)
        '${countTitles(plan.unknown)} that ${target.name} does not have '
            '${are(plan.unknown)} left out.',
      if (plan.items.isNotEmpty)
        'Nothing is removed. It takes ${roughTime(plan.estimate)}; keep Hoshi '
            'open meanwhile.',
    ].where((line) => line.isNotEmpty).join('\n');
  }
}

/// Every title with a tick. Returns those without one.
class _TitlePicker extends ConsumerStatefulWidget {
  const _TitlePicker(this.items, this.without, {required this.toTracker});

  final List<TransferItem> items;
  final Set<(MediaType, int)> without;
  final bool toTracker;

  @override
  ConsumerState<_TitlePicker> createState() => _TitlePickerState();
}

class _TitlePickerState extends ConsumerState<_TitlePicker> {
  late final _without = {...widget.without};
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final nameOf = ref.watch(titleOfProvider);
    String name(TransferItem item) =>
        item.media == null ? item.title : nameOf(item.media!);
    final words = _query.toLowerCase().trim();
    final shown = [
      for (final item in widget.items)
        if (name(item).toLowerCase().contains(words)) item,
    ]..sort((a, b) => name(a).compareTo(name(b)));
    final all = shown.every((item) => !_without.contains(item.key));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Find a title',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (text) => setState(() => _query = text),
          ),
        ),
        CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(words.isEmpty ? 'All of them' : 'All that were found'),
          value: all,
          onChanged: shown.isEmpty
              ? null
              : (on) => setState(() {
                  final keys = shown.map((item) => item.key);
                  on! ? _without.removeAll(keys) : _without.addAll(keys);
                }),
        ),
        const Divider(),
        Flexible(
          child: ListView.builder(
            itemCount: shown.length,
            itemExtent: 68,
            itemBuilder: (context, index) {
              final item = shown[index];
              final TransferItem(:from, :to, :type) = item;
              return CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                secondary: SizedBox(
                  height: 52,
                  child: CoverImage(
                    cover: item.media?.cover,
                    title: name(item),
                    radius: 8,
                  ),
                ),
                title: Text(
                  name(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    '${from.status.label(type)}, ${from.progress}',
                    if (widget.toTracker)
                      to == null ? 'new there' : 'there: ${to.progress}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                value: !_without.contains(item.key),
                onChanged: (on) => setState(
                  () =>
                      on! ? _without.remove(item.key) : _without.add(item.key),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _without),
              child: const Text('Done'),
            ),
          ),
        ),
      ],
    );
  }
}

String countTitles(int count) => count == 1 ? '1 title' : '$count titles';

String roughTime(Duration time) => switch (time.inSeconds / 60) {
  < 1 => 'less than a minute',
  < 1.5 => 'a minute',
  final minutes => '${minutes.round()} minutes',
};
