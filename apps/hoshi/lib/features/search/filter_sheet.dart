import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'filter_words.dart';

typedef FilterChoice = ({SearchFilters filters, bool hideMine});

/// Lets somebody say what titles have to be like. Null when they changed their
/// mind.
Future<FilterChoice?> chooseFilters(
  BuildContext context,
  MediaType type,
  FilterChoice choice,
) => showFloatingSheet<FilterChoice>(
  context,
  title: 'Filters',
  subtitle: type == MediaType.anime ? 'For anime' : 'For manga',
  icon: Icons.tune_rounded,
  builder: (_) => _FilterSheet(type, choice),
);

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet(this.type, this.choice);

  final MediaType type;
  final FilterChoice choice;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  static const _firstYear = 1970;
  static const _lengths = {
    MediaType.anime: [(null, 13), (14, 26), (27, 60), (61, null)],
    MediaType.manga: [(null, 20), (21, 100), (101, 300), (301, null)],
  };

  late var _filters = widget.choice.filters;
  late var _hideMine = widget.choice.hideMine;

  void _set(SearchFilters filters) => setState(() => _filters = filters);

  static Set<T> _with<T>(Set<T> set, T value, bool on) =>
      on ? {...set, value} : ({...set}..remove(value));

  @override
  Widget build(BuildContext context) {
    final fonts = Theme.of(context).textTheme;
    final anime = widget.type == MediaType.anime;
    final lastYear = DateTime.now().year + 1;
    final from = (_filters.fromYear ?? _firstYear).clamp(_firstYear, lastYear);
    final to = (_filters.toYear ?? lastYear).clamp(from, lastYear);

    Widget heading(String title, [String? value]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: fonts.titleSmall)),
          if (value != null)
            Text(
              value,
              style: fonts.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
        ],
      ),
    );

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(title),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
    );

    /// Several of [options] at once.
    List<Widget> several<T>(
      Iterable<T> options,
      Set<T> chosen,
      String Function(T) label,
      SearchFilters Function(Set<T>) change,
    ) => [
      for (final option in options)
        FilterChip(
          label: Text(label(option)),
          selected: chosen.contains(option),
          onSelected: (on) => _set(change(_with(chosen, option, on))),
        ),
    ];

    /// At most one of [options]. Tapping it again takes it back.
    List<Widget> one<T>(
      Iterable<T> options,
      T? chosen,
      String Function(T) label,
      SearchFilters Function(T?) change,
    ) => [
      for (final option in options)
        ChoiceChip(
          label: Text(label(option)),
          selected: chosen == option,
          onSelected: (on) => _set(change(on ? option : null)),
        ),
    ];

    final length = (_filters.minUnits, _filters.maxUnits);
    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: _filters.count == 0 && !_hideMine
              ? null
              : () => setState(() {
                  _filters = SearchFilters(order: _filters.order);
                  _hideMine = false;
                }),
          child: const Text('Clear all'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (filters: _filters, hideMine: _hideMine)),
          child: const Text('Show titles'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ref.watch(myListProvider(widget.type)).value != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Hide what is on my list', style: fonts.titleSmall),
              value: _hideMine,
              onChanged: (value) => setState(() => _hideMine = value),
            ),
          group('Genres', [
            Text(
              'Tap once for titles that have it, twice for titles that do not.',
              style: fonts.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            for (final genre in knownGenres)
              _WantChip(
                genre,
                wanted: _filters.genres,
                unwanted: _filters.withoutGenres,
                onChanged: (wanted, unwanted) => _set(
                  _filters.copyWith(genres: wanted, withoutGenres: unwanted),
                ),
              ),
          ]),
          _Themes(_filters, onChanged: _set),
          group(
            anime ? 'Kind of anime' : 'Kind of manga',
            several(
              MediaFormat.values.where((format) => format.type == widget.type),
              _filters.formats,
              (format) => format.label,
              (formats) => _filters.copyWith(formats: formats),
            ),
          ),
          group(
            'Status',
            several(
              AiringStatus.values,
              _filters.statuses,
              (status) => status.label,
              (statuses) => _filters.copyWith(statuses: statuses),
            ),
          ),
          heading(
            'First released',
            yearsLabel(_filters.fromYear, _filters.toYear),
          ),
          RangeSlider(
            min: _firstYear.toDouble(),
            max: lastYear.toDouble(),
            divisions: lastYear - _firstYear,
            values: RangeValues(from.toDouble(), to.toDouble()),
            labels: RangeLabels('$from', '$to'),
            semanticFormatterCallback: (value) => '${value.round()}',
            onChanged: (values) {
              final (from, to) = (values.start.round(), values.end.round());
              _set(
                _filters.copyWith(
                  years: (
                    from == _firstYear ? null : from,
                    // One year stays one, also the last.
                    to == lastYear && from != lastYear ? null : to,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          if (anime)
            group(
              'Season',
              one(
                MediaSeason.values,
                _filters.season,
                (season) => season.label,
                (season) => _filters.copyWith(season: (season,)),
              ),
            ),
          heading('Liked by at least', switch (_filters.minScore) {
            null => 'Any',
            final score => '$score%',
          }),
          Slider(
            max: 90,
            divisions: 18,
            value: (_filters.minScore ?? 0).toDouble(),
            label: '${_filters.minScore ?? 'Any'}',
            semanticFormatterCallback: (value) => '${value.round()}%',
            onChanged: (value) => _set(
              _filters.copyWith(minScore: (value == 0 ? null : value.round(),)),
            ),
          ),
          const SizedBox(height: 14),
          group(
            anime ? 'Episodes' : 'Chapters',
            one(
              _lengths[widget.type]!,
              length,
              (length) => rangeWords(length.$1, length.$2),
              (length) => _filters.copyWith(units: length ?? (null, null)),
            ),
          ),
          group(
            'Made in',
            one(
              MediaCountry.values,
              _filters.country,
              (country) => country.label,
              (country) => _filters.copyWith(country: (country,)),
            ),
          ),
          if (anime)
            group(
              'Based on',
              several(
                MediaOrigin.values,
                _filters.origins,
                (origin) => origin.label,
                (origins) => _filters.copyWith(origins: origins),
              ),
            ),
        ],
      ),
    );
  }
}

/// Goes from "either way" to wanted, to unwanted, and back.
class _WantChip extends StatelessWidget {
  const _WantChip(
    this.name, {
    required this.wanted,
    required this.unwanted,
    required this.onChanged,
    this.tooltip,
  });

  final String name;
  final Set<String> wanted;
  final Set<String> unwanted;
  final void Function(Set<String> wanted, Set<String> unwanted) onChanged;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final want = wanted.contains(name);
    final avoid = unwanted.contains(name);
    return Semantics(
      label: avoid ? 'Without $name' : null,
      excludeSemantics: avoid,
      child: FilterChip(
        tooltip: tooltip,
        label: Text(
          name,
          style: avoid
              ? TextStyle(
                  color: colors.onErrorContainer,
                  decoration: TextDecoration.lineThrough,
                )
              : null,
        ),
        showCheckmark: want,
        avatar: avoid
            ? Icon(
                Icons.block_rounded,
                size: 18,
                color: colors.onErrorContainer,
              )
            : null,
        backgroundColor: avoid ? colors.errorContainer : null,
        selected: want,
        onSelected: (_) => onChanged(
          want || avoid ? ({...wanted}..remove(name)) : {...wanted, name},
          want ? {...unwanted, name} : ({...unwanted}..remove(name)),
        ),
      ),
    );
  }
}

/// The hundreds of smaller themes, which have to be looked for.
class _Themes extends ConsumerStatefulWidget {
  const _Themes(this.filters, {required this.onChanged});

  final SearchFilters filters;
  final ValueChanged<SearchFilters> onChanged;

  @override
  ConsumerState<_Themes> createState() => _ThemesState();
}

class _ThemesState extends ConsumerState<_Themes> {
  static const _most = 14;

  /// A few to begin with.
  static const _ideas = [
    ...['Isekai', 'Magic', 'School', 'Time Manipulation', 'Coming of Age'],
    ...['Found Family', 'Martial Arts', 'Iyashikei'],
  ];

  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fonts = Theme.of(context).textTheme;
    final filters = widget.filters;
    final tags = ref.watch(tagsProvider);
    final words = _search.text.trim().toLowerCase();
    final chosen = {...filters.tags, ...filters.withoutTags};
    final all = tags.value ?? const <TagInfo>[];
    final found = words.isEmpty
        ? all.where((tag) => _ideas.contains(tag.name)).toList()
        : [
            // Those that begin with it first.
            for (final first in [true, false])
              for (final tag in all)
                if (tag.name.toLowerCase().startsWith(words) == first)
                  if (tag.name.toLowerCase().contains(words) ||
                      tag.group.toLowerCase().startsWith(words))
                    tag,
          ];
    final shown = {...chosen, for (final tag in found.take(_most)) tag.name};
    final about = {for (final tag in all) tag.name: tag.description};
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Themes', style: fonts.titleSmall),
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Find a theme, such as pirates',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final name in shown)
                _WantChip(
                  name,
                  tooltip: about[name],
                  wanted: filters.tags,
                  unwanted: filters.withoutTags,
                  onChanged: (wanted, unwanted) => widget.onChanged(
                    filters.copyWith(tags: wanted, withoutTags: unwanted),
                  ),
                ),
              if (tags.hasError && !tags.isLoading) ...[
                Text(errorMessage(tags.error!)),
                TextButton(
                  onPressed: () => ref.invalidate(tagsProvider),
                  child: const Text('Try again'),
                ),
              ] else if (tags.hasValue && words.isNotEmpty && found.isEmpty)
                Text('No theme is called "${_search.text.trim()}".')
              else if (found.length > _most)
                Text('and ${found.length - _most} more'),
            ],
          ),
        ],
      ),
    );
  }
}
