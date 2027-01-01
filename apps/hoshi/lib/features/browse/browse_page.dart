import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/feed.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/link_finder.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/source_match.dart';
import '../../core/widgets/back_to_top.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../extensions/extension_settings_list.dart';
import '../extensions/language_sheet.dart';
import '../extensions/open_link.dart';
import '../lists/list_picker.dart';
import 'everywhere_view.dart';
import 'feed.dart';
import 'source_chips.dart';
import 'source_filters.dart';

/// Popular, latest and search, for one source or for all of them at once.
class BrowsePage extends ConsumerStatefulWidget {
  const BrowsePage({
    super.key,
    this.query,
    this.sourceId,
    this.hidden = false,
    this.latest = false,
  });

  /// Words to begin with. Empty begins in the search field.
  final String? query;

  /// The extension to begin with. Null is for all of them.
  final String? sourceId;

  /// Whether to begin in the hidden extensions.
  final bool hidden;

  /// Whether to begin with what is new instead of what is popular.
  final bool latest;

  @override
  ConsumerState<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends ConsumerState<BrowsePage> {
  late final _search = TextEditingController(text: widget.query);
  late var _query = widget.query?.trim() ?? '';
  late var _listing = widget.latest
      ? SourceListing.latest
      : SourceListing.popular;

  /// Whether this looks in the hidden extensions, and only in them. Not kept:
  /// they are hidden again the next time.
  late var _hidden = widget.hidden;

  /// Null means all sources.
  late String? _sourceId = widget.sourceId;

  /// The words that were looked for everywhere when one source was opened from
  /// there. Null when it was chosen another way.
  String? _fromAll;

  /// Shows only titles that have all of the words. Not kept, as what is
  /// missing would be a riddle the next time.
  var _onlyClose = false;

  /// What was chosen for each source, whose filters are its own.
  final _filters = <(String?, MediaType), FilterChoices>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submit(String text) {
    if (webAddress(text) case final link?) {
      _search.clear();
      setState(() => _query = '');
      openPastedLink(context, ref, link);
    } else {
      setState(() => _query = text.trim());
    }
  }

  /// Shows [id] alone, or all of them, because the person chose that.
  void _choose(String? id) => setState(() {
    _sourceId = id;
    _fromAll = null;
  });

  /// Opens one of those that are shown together.
  void _open(String id) => setState(() {
    _sourceId = id;
    _fromAll = _query;
  });

  /// What there is to look in: those that are not hidden, or those that are.
  /// Opening a hidden one from its own page is asking for it, too.
  List<InstalledExtension> _sourcesOf(MediaType type) {
    final hidden = ref.watch(hiddenSourcesProvider(type)).value ?? const [];
    final shown = ref.watch(sourcesForProvider(type)).value;
    if (hidden.isNotEmpty && (_hidden || (shown?.isEmpty ?? false))) {
      return hidden;
    }
    return [...?shown, ...hidden.where((s) => s.id == widget.sourceId)];
  }

  void _look(SearchScope scope) {
    setState(() {
      _hidden = scope == SearchScope.hidden;
      _sourceId = null;
      _fromAll = null;
    });
    if (scope != SearchScope.hidden) {
      ref.change(Settings.searchScope, scope).ignore();
    }
  }

  /// The one that is shown alone. With one source there is nothing to choose.
  String? _selectedOf(List<InstalledExtension> sources) => sources.length == 1
      ? sources.single.id
      : sources.where((s) => s.id == _sourceId).firstOrNull?.id;

  /// What going back undoes on this page before it leaves it: a search, then
  /// filters, then having opened one source. Null when nothing is left.
  VoidCallback? _stepBack(MediaType type, String? selected) {
    final before = _fromAll ?? widget.query?.trim() ?? '';
    if (_query.isNotEmpty && _query != before) {
      return () {
        _search.text = before;
        setState(() => _query = before);
      };
    }
    if (_filters[(selected, type)] case final chosen? when !chosen.isEmpty) {
      return () => setState(() => _filters.remove((selected, type)));
    }
    return _fromAll == null ? null : () => _choose(null);
  }

  @override
  Widget build(BuildContext context) {
    final type = ref.setting(Settings.mediaType);
    final step = _stepBack(type, _selectedOf(_sourcesOf(type)));
    return PopScope(
      canPop: step == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) step?.call();
      },
      child: _page(context, type),
    );
  }

  Widget _page(BuildContext context, MediaType type) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PageHeader(
              title: 'Titles',
              back: true,
              trailing: MediaTypeSwitch(),
            ),
            Expanded(
              child: AsyncView(
                value: ref.watch(installedExtensionsProvider),
                data: (installed) {
                  final sources = _sourcesOf(type);
                  return sources.isEmpty
                      ? _noSources(context, type, installed.isNotEmpty)
                      : _content(context, type, sources);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noSources(BuildContext context, MediaType type, bool hasOthers) =>
      MessageView(
        icon: Icons.extension_outlined,
        title: 'No ${type.name} sources',
        message: hasOthers
            ? 'None of the extensions that are switched on offer ${type.name}.'
            : 'Extensions connect Hoshi to the sites you want to use. '
                  'Install one to start browsing.',
        action: FilledButton(
          onPressed: () => context.push(Routes.installed),
          child: const Text('Get extensions'),
        ),
      );

  Future<void> _chooseSource(
    List<InstalledExtension> sources,
    String? selected,
  ) async {
    final chosen = await pickFromList(
      context,
      title: 'Look in',
      icon: Icons.extension_rounded,
      hint: 'Find an extension',
      names: {
        '': 'All of them',
        for (final source in sources) source.id: source.manifest.name,
      },
      current: selected ?? '',
    );
    if (chosen == null || !mounted) return;
    _choose(chosen.isEmpty ? null : chosen);
  }

  Widget _content(
    BuildContext context,
    MediaType type,
    List<InstalledExtension> sources,
  ) {
    final selected = _selectedOf(sources);
    final choices = _filters[(selected, type)] ?? const FilterChoices.none();
    final filters = selected == null
        ? const <SourceFilter>[]
        : ref
                  .watch(
                    sourceFiltersProvider((sourceId: selected, type: type)),
                  )
                  .value ??
              const <SourceFilter>[];
    FeedKey keyFor(String sourceId) => (
      sourceId: sourceId,
      type: type,
      listing: _listing,
      query: _query,
      filters: sourceId == selected ? choices : const FilterChoices.none(),
    );
    final onChosen = Theme.of(context).chipTheme.checkmarkColor;
    final searching = _query.isNotEmpty || !choices.isEmpty;
    final one = sources.where((s) => s.id == selected).firstOrNull;
    final isSettable = one != null && hasSettings(one.manifest);
    List<InstalledExtension> within(SearchScope scope) =>
        ref.watch(searchSourcesProvider((type: type, scope: scope))).value ??
        const [];
    final hidden = within(SearchScope.hidden);
    final all = within(SearchScope.all);
    final looksInHidden = hidden.isNotEmpty && (_hidden || all.isEmpty);
    // With one that is not hidden, too, there is something to choose from.
    final offersScopes =
        selected == null ||
        looksInHidden ||
        sources.length == 1 && hidden.isNotEmpty;
    final forTitles = within(SearchScope.titles);
    final kept = ref.setting(Settings.searchScope);
    final scope = looksInHidden
        ? SearchScope.hidden
        // Those that were in it may be gone.
        : within(kept).isEmpty ||
              kept == SearchScope.titles && forTitles.length == all.length
        ? SearchScope.all
        : kept;
    final asked = within(scope);
    final onlyFound = ref.setting(Settings.searchFound);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: ValueListenableBuilder(
            valueListenable: _search,
            builder: (context, value, _) => TextField(
              controller: _search,
              autofocus: widget.query?.isEmpty ?? false,
              onSubmitted: _submit,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: selected == null
                    ? 'Find ${type.name} in ${asked.length} '
                          '${asked.length == 1 ? 'extension' : 'extensions'}'
                    : 'Find ${type.name} in '
                          '${sources.firstWhere((s) => s.id == selected).manifest.name}',
                prefixIcon: const Icon(Icons.travel_explore_rounded),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          _submit('');
                        },
                      ),
              ),
            ),
          ),
        ),
        if (sources.length > 1)
          SourceChips(
            sources,
            all: looksInHidden ? 'All hidden' : 'All extensions',
            selected: selected,
            onSelected: _choose,
            onMore: () => _chooseSource(sources, selected),
          ),
        if (!searching || offersScopes || filters.isNotEmpty || isSettable)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(gutter, 10, gutter, 10),
            child: Row(
              spacing: 8,
              children: [
                if (offersScopes) ...[
                  _FilterChip(
                    icon: Icons.done_all_rounded,
                    label: 'All ${all.length}',
                    selected: scope == SearchScope.all,
                    onTap: () => _look(SearchScope.all),
                  ),
                  _FilterChip(
                    icon: Icons.push_pin_rounded,
                    label: switch (within(SearchScope.pinned).length) {
                      0 => 'Pinned',
                      final count => 'Pinned $count',
                    },
                    selected: scope == SearchScope.pinned,
                    onTap: () => within(SearchScope.pinned).isEmpty
                        ? showMessage(
                            context,
                            'Hold an extension in the list of Extensions to '
                            'pin it',
                          )
                        : _look(SearchScope.pinned),
                  ),
                  // Without one that is left out it would be the same as all.
                  if (forTitles.isNotEmpty && forTitles.length < all.length)
                    _FilterChip(
                      icon: Icons.web_stories_rounded,
                      label: 'Used on title pages ${forTitles.length}',
                      selected: scope == SearchScope.titles,
                      onTap: () => _look(SearchScope.titles),
                    ),
                  if (hidden.isNotEmpty)
                    _FilterChip(
                      icon: Icons.hide_source_rounded,
                      label: 'Hidden ${hidden.length}',
                      selected: scope == SearchScope.hidden,
                      onTap: () => _look(SearchScope.hidden),
                    ),
                ],
                if (selected == null) ...[
                  const SizedBox(height: 24, child: VerticalDivider(width: 8)),
                  if (searching) ...[
                    _FilterChip(
                      icon: Icons.filter_list_rounded,
                      label: 'Has results',
                      selected: onlyFound,
                      onTap: () =>
                          ref.change(Settings.searchFound, !onlyFound).ignore(),
                    ),
                    _FilterChip(
                      icon: Icons.spellcheck_rounded,
                      label: 'Close matches',
                      selected: _onlyClose,
                      onTap: () => setState(() => _onlyClose = !_onlyClose),
                    ),
                  ],
                ],
                if (!searching)
                  for (final (listing, label) in [
                    (SourceListing.popular, 'Popular'),
                    (SourceListing.latest, 'Latest'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      showCheckmark: false,
                      selected: _listing == listing,
                      onSelected: (_) => setState(() => _listing = listing),
                    ),
                if (filters.isNotEmpty)
                  InputChip(
                    avatar: Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: choices.isEmpty ? null : onChosen,
                    ),
                    deleteIcon: const Icon(Icons.close_rounded, size: 18),
                    deleteIconColor: onChosen,
                    label: Text(
                      choices.isEmpty ? 'Filters' : 'Filters ${choices.count}',
                    ),
                    showCheckmark: false,
                    selected: !choices.isEmpty,
                    onPressed: () async {
                      final chosen = await chooseSourceFilters(
                        context,
                        name: sources
                            .firstWhere((s) => s.id == selected)
                            .manifest
                            .name,
                        filters: filters,
                        choices: choices,
                      );
                      if (chosen != null && mounted) {
                        setState(() => _filters[(selected, type)] = chosen);
                      }
                    },
                    deleteButtonTooltipMessage: 'Clear filters',
                    onDeleted: choices.isEmpty
                        ? null
                        : () =>
                              setState(() => _filters.remove((selected, type))),
                  ),
                if (isSettable)
                  ActionChip(
                    avatar: const Icon(Icons.settings_rounded, size: 18),
                    label: const Text('Settings'),
                    onPressed: () => showExtensionSettings(context, one),
                  ),
              ],
            ),
          ),
        if (searching &&
            selected != null &&
            !offersScopes &&
            filters.isEmpty &&
            !isSettable)
          const SizedBox(height: 10),
        Expanded(
          child: FadeSwitcher(
            child: selected != null
                ? _FeedGrid(keyFor(selected), key: ValueKey(keyFor(selected)))
                : _query.isNotEmpty
                ? EverywhereView(
                    (query: _query, type: type, scope: scope),
                    key: ValueKey((type, _query, scope)),
                    onShowAll: _open,
                    onlyFound: onlyFound,
                    onlyClose: _onlyClose,
                  )
                : ListView.builder(
                    key: ValueKey((type, _listing, scope)),
                    padding: EdgeInsets.only(
                      bottom: BottomClearance.of(context),
                    ),
                    itemCount: asked.length,
                    itemBuilder: (_, index) {
                      final source = asked[index];
                      return _FeedShelf(
                        keyFor(source.id),
                        key: ValueKey(source.id),
                        name: source.manifest.name,
                        onShowAll: () => _open(source.id),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Narrows down a search in all extensions.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: Icon(
      icon,
      size: 18,
      color: selected
          ? Theme.of(context).chipTheme.checkmarkColor
          : Theme.of(context).colorScheme.primary,
    ),
    label: Text(label),
    showCheckmark: false,
    selected: selected,
    onSelected: (_) => onTap(),
  );
}

/// [from] names the list it is in; see [CoverFlight.from].
TitleTile sourceTile(
  BuildContext context,
  String sourceId,
  MediaEntry entry, {
  String from = 'browse',
}) {
  final key = (sourceId: sourceId, entryId: entry.id, type: entry.type);
  final flight = CoverFlight(
    from: from,
    id: key,
    title: entry.title,
    cover: entry.cover,
  );
  return TitleTile(
    flight: flight,
    onTap: () => context.push(Routes.title(key), extra: flight),
    onLongPress: () => showListPicker(context, key, entry),
  );
}

MessageView _nothingFound(String query, {bool filtered = false}) => MessageView(
  icon: Icons.search_off,
  title: query.isNotEmpty
      ? 'No results for “$query”'
      : filtered
      ? 'Nothing fits these filters'
      : 'Nothing here yet',
  message: filtered
      ? 'Take away a filter or two.'
      : query.isEmpty
      ? 'This source returned no titles.'
      : 'Check the spelling or try fewer words.',
);

class _FeedGrid extends ConsumerWidget {
  const _FeedGrid(this.feedKey, {super.key});

  final FeedKey feedKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = feedProvider(feedKey);
    return AsyncView(
      value: ref.watch(provider),
      loading: const TitleGridSkeleton(),
      onRetry: () => ref
        ..invalidate(sourceProvider(feedKey.sourceId))
        ..invalidate(provider),
      data: (feed) {
        if (feed.entries.isEmpty) {
          return _nothingFound(
            feedKey.query,
            filtered: !feedKey.filters.isEmpty,
          );
        }
        return BackToTop(
          builder: (controller) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: CustomScrollView(
              controller: controller,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                TitleGrid(
                  count: feed.entries.length,
                  itemBuilder: (index) => sourceTile(
                    context,
                    feedKey.sourceId,
                    feed.entries[index],
                  ),
                ),
                if (feed.nextPage != null)
                  SliverToBoxAdapter(
                    child: LoadMore(
                      // Rebuilt for each page, so it asks again if it is still
                      // on screen after the last page arrived.
                      key: ValueKey(feed.nextPage),
                      error: feed.moreError,
                      onLoad: () => ref.read(provider.notifier).loadMore(),
                    ),
                  ),
                const SliverToBoxAdapter(child: BottomClearance()),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The start of one source's list, for the "All extensions" view. One source
/// failing does not affect the others.
class _FeedShelf extends ConsumerStatefulWidget {
  const _FeedShelf(
    this.feedKey, {
    super.key,
    required this.name,
    required this.onShowAll,
  });

  final FeedKey feedKey;
  final String name;
  final VoidCallback onShowAll;

  @override
  ConsumerState<_FeedShelf> createState() => _FeedShelfState();
}

class _FeedShelfState extends ConsumerState<_FeedShelf>
    with AutomaticKeepAliveClientMixin {
  /// Its site is not asked again each time it comes back into view.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final _FeedShelf(:feedKey, :name, :onShowAll) = widget;
    final feed = ref.watch(feedProvider(feedKey));
    return Column(
      children: [
        SectionTitle(
          name,
          trailing: TextButton(
            onPressed: onShowAll,
            child: const Text('Show all'),
          ),
        ),
        switch (feed) {
          AsyncValue(:final error?) => _note(context, errorMessage(error)),
          AsyncValue(value: Feed(:final entries)) when entries.isEmpty => _note(
            context,
            'No results',
          ),
          AsyncValue(value: Feed(:final entries)) => TitleShelf(
            count: entries.length,
            itemBuilder: (index) =>
                sourceTile(context, feedKey.sourceId, entries[index]),
          ),
          _ => const Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Skeleton(width: double.infinity, height: 198),
          ),
        },
      ],
    );
  }

  Widget _note(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: gutter),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}
