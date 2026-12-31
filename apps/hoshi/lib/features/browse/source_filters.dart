import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';

/// How the titles of a source can be narrowed down. Asked once, because many
/// sites say it on a page of its own.
final sourceFiltersProvider =
    FutureProvider.family<
      List<SourceFilter>,
      ({String sourceId, MediaType type})
    >((ref, key) async {
      final source = await ref.watch(sourceProvider(key.sourceId).future);
      return source.filters(key.type);
    });

/// Null when somebody changed their mind.
Future<FilterChoices?> chooseSourceFilters(
  BuildContext context, {
  required String name,
  required List<SourceFilter> filters,
  required FilterChoices choices,
}) => showFloatingSheet<FilterChoices>(
  context,
  title: 'Filters',
  subtitle: 'Of $name',
  icon: Icons.tune_rounded,
  builder: (_) => _SourceFilterSheet(filters, choices),
);

class _SourceFilterSheet extends StatefulWidget {
  const _SourceFilterSheet(this.filters, this.choices);

  final List<SourceFilter> filters;
  final FilterChoices choices;

  @override
  State<_SourceFilterSheet> createState() => _SourceFilterSheetState();
}

class _SourceFilterSheetState extends State<_SourceFilterSheet> {
  /// Some sites have hundreds of tags.
  static const _few = 18;
  static const _short = 6;

  late var _choices = widget.choices;
  final _opened = <String>{};

  /// To empty the text fields along with the rest.
  var _round = 0;

  void _put(String key, Iterable<String> chosen) =>
      setState(() => _choices = _choices.put(key, chosen));

  /// From "not chosen" to "with", then to "without" where that is possible.
  void _step(SourceFilter filter, String value) {
    final wanted = _choices[filter.key];
    final unwanted = _choices[filter.excludeKey];
    if (wanted.contains(value)) {
      _put(filter.key, wanted.where((v) => v != value));
      if (filter.canExclude) _put(filter.excludeKey, [...unwanted, value]);
    } else if (unwanted.contains(value)) {
      _put(filter.excludeKey, unwanted.where((v) => v != value));
    } else {
      _put(filter.key, [...wanted, value]);
    }
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    actions: [
      OutlinedButton(
        onPressed: _choices.isEmpty
            ? null
            : () => setState(() {
                _choices = const FilterChoices.none();
                _round++;
              }),
        child: const Text('Clear all'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _choices),
        child: const Text('Show titles'),
      ),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [for (final filter in widget.filters) _filter(filter)],
    ),
  );

  Widget _filter(SourceFilter filter) => switch (filter.kind) {
    FilterKind.toggle => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(filter.title),
      value: _choices[filter.key].isNotEmpty,
      onChanged: (on) => _put(filter.key, [if (on) 'true']),
    ),
    FilterKind.text => TextFormField(
      key: ValueKey((filter.key, _round)),
      initialValue: _choices[filter.key].firstOrNull,
      decoration: InputDecoration(labelText: filter.title),
      onChanged: (text) =>
          _put(filter.key, [if (text.trim().isNotEmpty) text.trim()]),
    ),
    // A long list would push the other filters far down.
    FilterKind.one when filter.options.length > _short => _menu(filter),
    FilterKind.one || FilterKind.many => _options(filter),
  };

  Widget _menu(SourceFilter filter) {
    final chosen = _choices[filter.key].firstOrNull;
    return DropdownButtonFormField<String>(
      key: ValueKey((filter.key, _round)),
      initialValue: chosen ?? '',
      isExpanded: true,
      decoration: InputDecoration(labelText: filter.title),
      items: [
        const DropdownMenuItem(value: '', child: Text('Any')),
        for (final option in filter.options)
          DropdownMenuItem(
            value: option.value,
            child: Text(option.label, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) =>
          _put(filter.key, [if (value != null && value.isNotEmpty) value]),
    );
  }

  Widget _options(SourceFilter filter) {
    final theme = Theme.of(context);
    final wanted = _choices[filter.key];
    final unwanted = _choices[filter.excludeKey];
    bool chosen(FilterOption o) =>
        wanted.contains(o.value) || unwanted.contains(o.value);
    final all =
        filter.options.length <= _few + 4 || _opened.contains(filter.key);
    final shown = [
      for (final (index, option) in filter.options.indexed)
        // What was chosen stays in sight.
        if (all || index < _few || chosen(option)) option,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(filter.title, style: theme.textTheme.titleSmall),
        if (filter.canExclude)
          Text(
            'Tap twice to leave something out',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in shown)
              if (filter.kind == FilterKind.one)
                ChoiceChip(
                  label: Text(option.label),
                  selected: wanted.contains(option.value),
                  onSelected: (on) => _put(filter.key, [if (on) option.value]),
                )
              else if (unwanted.contains(option.value))
                FilterChip(
                  label: Text(
                    option.label,
                    semanticsLabel: 'Without ${option.label}',
                    style: TextStyle(
                      color: theme.colorScheme.onErrorContainer,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  avatar: Icon(
                    Icons.block_rounded,
                    size: 18,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  backgroundColor: theme.colorScheme.errorContainer,
                  onSelected: (_) => _step(filter, option.value),
                )
              else
                FilterChip(
                  label: Text(option.label),
                  selected: wanted.contains(option.value),
                  onSelected: (_) => _step(filter, option.value),
                ),
            if (!all)
              ActionChip(
                label: Text('${filter.options.length - shown.length} more'),
                avatar: const Icon(Icons.expand_more_rounded, size: 18),
                onPressed: () => setState(() => _opened.add(filter.key)),
              ),
          ],
        ),
      ],
    );
  }
}
