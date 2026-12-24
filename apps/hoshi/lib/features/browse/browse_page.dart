import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/feed.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../lists/list_picker.dart';
import 'feed.dart';

/// Popular, latest and search, for one source or for all of them at once.
class BrowsePage extends ConsumerStatefulWidget {
  const BrowsePage({super.key});

  @override
  ConsumerState<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends ConsumerState<BrowsePage> {
  final _search = TextEditingController();
  var _query = '';
  var _listing = SourceListing.popular;

  /// Null means all sources.
  String? _sourceId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submit(String text) => setState(() => _query = text.trim());

  @override
  Widget build(BuildContext context) {
    final type = ref.setting(Settings.mediaType);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PageHeader(
              title: 'Sources',
              back: true,
              trailing: MediaTypeSwitch(),
            ),
            Expanded(
              child: AsyncView(
                value: ref.watch(installedExtensionsProvider),
                data: (installed) {
                  final sources = [
                    for (final extension in installed)
                      if (extension.enabled &&
                          extension.manifest.types.contains(type))
                        extension,
                  ];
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
          onPressed: () => context.go(Routes.extensions),
          child: const Text('Get extensions'),
        ),
      );

  Widget _content(
    BuildContext context,
    MediaType type,
    List<InstalledExtension> sources,
  ) {
    // With one source there is nothing to choose, so go straight to it.
    final selected = sources.length == 1
        ? sources.single.id
        : sources.where((s) => s.id == _sourceId).firstOrNull?.id;
    FeedKey keyFor(String sourceId) =>
        (sourceId: sourceId, type: type, listing: _listing, query: _query);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: ValueListenableBuilder(
            valueListenable: _search,
            builder: (context, value, _) => TextField(
              controller: _search,
              onSubmitted: _submit,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search ${type.name}',
                prefixIcon: const Icon(Icons.search_rounded),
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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 10),
          child: Row(
            spacing: 8,
            children: [
              if (_query.isEmpty)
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
              if (sources.length > 1) ...[
                if (_query.isEmpty)
                  const SizedBox(height: 24, child: VerticalDivider(width: 9)),
                ChoiceChip(
                  label: const Text('All sources'),
                  showCheckmark: false,
                  selected: selected == null,
                  onSelected: (_) => setState(() => _sourceId = null),
                ),
                for (final source in sources)
                  ChoiceChip(
                    label: Text(source.manifest.name),
                    showCheckmark: false,
                    selected: selected == source.id,
                    onSelected: (_) => setState(() => _sourceId = source.id),
                  ),
              ],
            ],
          ),
        ),
        Expanded(
          child: FadeSwitcher(
            child: selected != null
                ? _FeedGrid(keyFor(selected), key: ValueKey(keyFor(selected)))
                : ListView(
                    key: ValueKey((type, _listing, _query)),
                    padding: EdgeInsets.only(
                      bottom: BottomClearance.of(context),
                    ),
                    children: [
                      for (final source in sources)
                        _FeedShelf(
                          keyFor(source.id),
                          name: source.manifest.name,
                          onShowAll: () =>
                              setState(() => _sourceId = source.id),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

TitleTile _tile(BuildContext context, String sourceId, MediaEntry entry) {
  final key = (sourceId: sourceId, entryId: entry.id, type: entry.type);
  final flight = CoverFlight(
    from: 'browse',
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

MessageView _nothingFound(String query) => MessageView(
  icon: Icons.search_off,
  title: query.isEmpty ? 'Nothing here yet' : 'No results for “$query”',
  message: query.isEmpty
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
        if (feed.entries.isEmpty) return _nothingFound(feedKey.query);
        return RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              TitleGrid(
                count: feed.entries.length,
                itemBuilder: (index) =>
                    _tile(context, feedKey.sourceId, feed.entries[index]),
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
        );
      },
    );
  }
}

/// The start of one source's list, for the "All sources" view. One source
/// failing does not affect the others.
class _FeedShelf extends ConsumerWidget {
  const _FeedShelf(this.feedKey, {required this.name, required this.onShowAll});

  final FeedKey feedKey;
  final String name;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                _tile(context, feedKey.sourceId, entries[index]),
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
