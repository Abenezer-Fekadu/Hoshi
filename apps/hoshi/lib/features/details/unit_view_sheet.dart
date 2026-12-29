import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/haptics.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'unit_view.dart';

/// How to show the episodes or chapters of [key]. What is changed can be seen
/// at once in the list behind it.
Future<void> showUnitViewSheet(BuildContext context, TitleKey key) =>
    showFloatingSheet<void>(
      context,
      title: key.type == MediaType.manga ? 'Chapters' : 'Episodes',
      subtitle: 'Filter, sort and display, for this title',
      icon: Icons.tune_rounded,
      builder: (_) => _ViewSheet(key),
    );

enum _Part {
  filter('Filter'),
  sort('Sort'),
  display('Display');

  const _Part(this.label);

  final String label;
}

class _ViewSheet extends ConsumerStatefulWidget {
  const _ViewSheet(this.titleKey);

  final TitleKey titleKey;

  @override
  ConsumerState<_ViewSheet> createState() => _ViewSheetState();
}

class _ViewSheetState extends ConsumerState<_ViewSheet> {
  var _part = _Part.filter;

  @override
  Widget build(BuildContext context) {
    final key = widget.titleKey;
    final manga = key.type == MediaType.manga;
    final view = ref.watch(
      preferencesProvider.select((p) => UnitView.of(p, key)),
    );
    final forAll = ref.watch(
      preferencesProvider.select((p) => UnitView.forAll(p, key.type)),
    );
    final preferences = ref.read(preferencesProvider.notifier);
    void save(UnitView view) {
      Haptics.choose();
      view.saveFor(key, preferences).ignore();
    }

    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: view == forAll ? null : () => save(forAll),
          child: const Text('Reset'),
        ),
        FilledButton(
          onPressed: view == forAll
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  await view.saveForAll(key, preferences);
                  showMessageOn(
                    messenger,
                    'All ${manga ? 'manga' : 'anime'} look like this now, '
                    'except for those you changed yourself',
                  );
                },
          child: Text(manga ? 'Use for all manga' : 'Use for all anime'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Center(
            child: PillSwitch(
              options: {for (final part in _Part.values) part: part.label},
              optionWidth: 96,
              value: _part,
              onChanged: (part) => setState(() => _part = part),
            ),
          ),
          ...switch (_part) {
            _Part.filter => _filter(view, manga, save),
            _Part.sort => _sort(view, save),
            _Part.display => _display(view, manga, save),
          },
        ],
      ),
    );
  }

  List<Widget> _filter(
    UnitView view,
    bool manga,
    ValueChanged<UnitView> save,
  ) => [
    _WantRow(
      manga ? 'Read' : 'Watched',
      view.finished,
      (want) => save(view.copyWith(finished: want)),
    ),
    _WantRow(
      'Bookmarked',
      view.bookmarked,
      (want) => save(view.copyWith(bookmarked: want)),
    ),
    if (widget.titleKey.sourceId != localSourceId)
      _WantRow(
        'Downloaded',
        view.downloaded,
        (want) => save(view.copyWith(downloaded: want)),
      ),
  ];

  List<Widget> _sort(UnitView view, ValueChanged<UnitView> save) => [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final sort in UnitSort.values)
          ChoiceChip(
            label: Text(sort.label),
            selected: view.sort == sort,
            onSelected: (_) => save(view.copyWith(sort: sort)),
          ),
      ],
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(view.sort == UnitSort.name ? 'From Z to A' : 'Newest first'),
      value: view.newestFirst,
      onChanged: (on) => save(view.copyWith(newestFirst: on)),
    ),
  ];

  List<Widget> _display(
    UnitView view,
    bool manga,
    ValueChanged<UnitView> save,
  ) => [
    Center(
      child: PillSwitch(
        options: {for (final layout in UnitLayout.values) layout: layout.label},
        optionWidth: 96,
        value: view.layout,
        onChanged: (layout) => save(view.copyWith(layout: layout)),
      ),
    ),
    if (view.layout != UnitLayout.grid) ...[
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Names'),
        subtitle: Text(
          manga
              ? 'Without them, only “Chapter 5”'
              : 'Without them, only “Episode 5”, which gives nothing away',
        ),
        value: view.names,
        onChanged: (on) => save(view.copyWith(names: on)),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Dates'),
        value: view.dates,
        onChanged: (on) => save(view.copyWith(dates: on)),
      ),
      if (!manga && view.layout == UnitLayout.list)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pictures and descriptions'),
          subtitle: const Text('Where they are known'),
          value: view.pictures,
          onChanged: (on) => save(view.copyWith(pictures: on)),
        ),
    ],
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(manga ? 'Missing chapters' : 'Missing episodes'),
      subtitle: const Text('Says which numbers the source skips'),
      value: view.missing,
      onChanged: (on) => save(view.copyWith(missing: on)),
    ),
  ];
}

/// All of them, only those with a mark, or only those without.
class _WantRow extends StatelessWidget {
  const _WantRow(this.title, this.want, this.onChanged);

  final String title;
  final Want want;
  final ValueChanged<Want> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.bodyLarge),
      ),
      Semantics(
        container: true,
        label: title,
        child: PillSwitch(
          options: const {
            Want.any: 'All',
            Want.only: 'Only',
            Want.without: 'Not',
          },
          optionWidth: 58,
          value: want,
          onChanged: onChanged,
        ),
      ),
    ],
  );
}
