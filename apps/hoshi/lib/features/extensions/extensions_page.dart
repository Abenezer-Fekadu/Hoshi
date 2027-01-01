import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/back_to_top.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/fold.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../about/help.dart';
import 'arrange_extensions.dart';
import 'extension_actions.dart';
import 'extension_providers.dart';
import 'extension_standing.dart';
import 'extension_updates.dart';
import 'extension_widgets.dart';
import 'find_titles.dart';
import 'language_sheet.dart';
import 'repositories_sheet.dart';
import 'repository_actions.dart';

class ExtensionsPage extends ConsumerStatefulWidget {
  const ExtensionsPage({super.key, this.isOnTop = false});

  /// Whether it lies on another page, to go back to.
  final bool isOnTop;

  @override
  ConsumerState<ExtensionsPage> createState() => _ExtensionsPageState();
}

class _ExtensionsPageState extends ConsumerState<ExtensionsPage> {
  /// What to show. Nothing chosen shows it all.
  final _groups = <_Group>{};

  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final installed = ref.watch(installedExtensionsProvider);
    final repositories = ref.watch(repositoriesProvider);
    final type = ref.setting(Settings.mediaType);
    void manage() => showRepositories(context);

    return PageColumn(
      child: Column(
        children: [
          PageHeader(
            title: 'Extensions',
            back: widget.isOnTop,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                // No room for its name beside the arrow.
                if (widget.isOnTop)
                  FloatingIconButton(
                    icon: Icons.dns_outlined,
                    label: 'Repositories',
                    onTap: manage,
                  )
                else
                  TextButton.icon(
                    onPressed: manage,
                    icon: const Icon(Icons.dns_outlined, size: 20),
                    label: const Text('Repositories'),
                  ),
                const HelpButton(HelpTopic.extensions),
              ],
            ),
          ),
          Expanded(
            child: AsyncView(
              value: installed,
              data: (installed) => AsyncView(
                value: repositories,
                data: (repositories) =>
                    installed.isEmpty && repositories.isEmpty
                    ? Column(
                        children: [
                          const _LocalSources(),
                          Expanded(
                            child: MessageView(
                              icon: Icons.extension_outlined,
                              title: 'Add a repository to begin',
                              message:
                                  'A repository is a list of extensions. Add the '
                                  'address of one and its extensions appear here.',
                              action: FilledButton(
                                onPressed: manage,
                                child: const Text('Add repository'),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              gutter,
                              0,
                              gutter,
                              12,
                            ),
                            child: MediaTypeSwitch(optionWidth: 170),
                          ),
                          Expanded(
                            // From the top for each.
                            child: BackToTop(
                              key: ValueKey(type),
                              builder: (controller) => _content(
                                controller,
                                type,
                                installed,
                                repositories,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The search for extensions. It stays in view, as the list below can be
  /// very long.
  Widget _finder() => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 10),
      child: TextField(
        controller: _search,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Find an extension',
          prefixIcon: const Icon(Icons.extension_outlined),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(_search.clear),
                ),
        ),
      ),
    ),
  );

  /// What [repositories] have that is not installed, for each that answered.
  Map<String, List<ExtensionListing>> _available(
    List<InstalledExtension> installed,
    List<Repository> repositories,
  ) {
    final here = {for (final extension in installed) extension.id};
    final adult = ref.setting(Settings.showAdult);
    return {
      for (final repository in repositories)
        if (ref.watch(repositoryIndexProvider(repository.url)).value
            case final index?)
          repository.url: [
            for (final listing in index.extensions)
              if (!here.contains(listing.manifest.id) &&
                  (adult || !listing.manifest.isAdult))
                listing,
          ],
    };
  }

  Widget _content(
    ScrollController controller,
    MediaType type,
    List<InstalledExtension> everything,
    List<Repository> repositories,
  ) {
    final hiddenIds = ref.watch(hiddenExtensionsProvider);
    final installed =
        ref.watch(shownExtensionsProvider(type)).value ?? const [];
    final hidden = [
      for (final extension
          in ref.watch(orderedExtensionsProvider(type)).value ??
              const <InstalledExtension>[])
        if (hiddenIds.contains(extension.id)) extension,
    ];
    // The last one may just have been shown again.
    final showsHidden = _groups.contains(_Group.hidden) && hidden.isNotEmpty;
    final waiting = ref.watch(newUpdatesProvider);
    final updates = {
      for (final extension in installed) extension.id: ?waiting[extension.id],
    };
    final available = _available(everything, repositories);
    final chosen = idsIn(ref.setting(Settings.extensionLanguages));
    // Counted only when it is asked for.
    Map<String, int> count() {
      final offered = <String, int>{};
      void add(SourceManifest manifest) {
        for (final code in _languagesOf(manifest)) {
          offered[code] = (offered[code] ?? 0) + 1;
        }
      }

      for (final listings in available.values) {
        for (final listing in listings) {
          add(listing.manifest);
        }
      }
      for (final extension in installed) {
        add(extension.manifest);
      }
      return offered;
    }

    final words = _search.text.trim().toLowerCase();
    bool matches(SourceManifest manifest) =>
        manifest.types.contains(type) &&
        (words.isEmpty ||
            manifest.name.toLowerCase().contains(words) ||
            manifest.id.contains(words) ||
            manifest.hosts.any((host) => host.contains(words)));
    final fitting = {
      for (final MapEntry(key: url, value: listings) in available.entries)
        url: [
          for (final listing in listings)
            if (_speaks(listing.manifest, chosen) && matches(listing.manifest))
              listing,
        ],
    };
    final counts = {
      _Group.installed: installed.where((e) => matches(e.manifest)).length,
      _Group.updates: installed
          .where((e) => updates.containsKey(e.id) && matches(e.manifest))
          .length,
      _Group.others: fitting.values.fold(0, (sum, list) => sum + list.length),
      _Group.hidden: hidden.where((e) => matches(e.manifest)).length,
    };
    final unfiltered =
        _groups.isEmpty ||
        (_groups.length == 1 &&
            _groups.contains(_Group.hidden) &&
            !showsHidden);
    final installedOpen = isFoldOpen(ref, 'installed');
    final shown = [
      for (final extension in installed)
        if (matches(extension.manifest) &&
            (unfiltered ||
                _groups.contains(_Group.installed) ||
                (_groups.contains(_Group.updates) &&
                    updates.containsKey(extension.id))))
          extension,
    ];
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(repositoryIndexProvider),
      // Built as it is scrolled to: repositories can have thousands.
      child: CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          // Always there, so that typing goes on in the search below.
          SliverToBoxAdapter(
            child: words.isEmpty
                ? Column(
                    spacing: 10,
                    children: [const _LocalSources(), FindTitles(type)],
                  )
                : installed.isEmpty
                ? null
                : FindWords(_search.text.trim()),
          ),
          PinnedHeaderSliver(child: _finder()),
          SliverList.list(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 2, gutter, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.translate_rounded, size: 18),
                      label: Text(switch (chosen) {
                        [] => 'All languages',
                        [final one] => languageName(one),
                        _ => '${chosen.length} languages',
                      }),
                      onPressed: () => chooseLanguages(context, ref, count()),
                    ),
                    for (final group in _Group.values)
                      if (group != _Group.hidden || hidden.isNotEmpty)
                        FilterChip(
                          label: Text('${group.label} ${counts[group]}'),
                          selected: _groups.contains(group),
                          onSelected: (on) => setState(
                            () =>
                                on ? _groups.add(group) : _groups.remove(group),
                          ),
                        ),
                  ],
                ),
              ),
              if (shown.isNotEmpty)
                SectionTitle(
                  'Installed',
                  open: words.isEmpty ? installedOpen : null,
                  onFold: words.isEmpty
                      ? () => toggleFold(ref, 'installed')
                      : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (installed.length > 1)
                        IconButton(
                          tooltip: 'Change the order for ${type.name}',
                          icon: const Icon(Icons.swap_vert_rounded),
                          onPressed: () => arrangeExtensions(context, type),
                        ),
                    ],
                  ),
                ),
              if (shown.isNotEmpty && updates.length > 1)
                _UpdateAll(installed, updates),
              if (words.isEmpty && waiting.length > updates.length)
                _OtherUpdates(type, waiting.length - updates.length),
            ],
          ),
          SliverList.builder(
            itemCount: installedOpen || words.isNotEmpty ? shown.length : 0,
            itemBuilder: (_, index) =>
                _InstalledRow(shown[index], key: ValueKey(shown[index].id)),
          ),
          if (showsHidden) ...[
            SliverToBoxAdapter(
              child: SectionTitle(
                'Hidden',
                trailing: TextButton.icon(
                  onPressed: () => context.push(Routes.findHidden),
                  icon: const Icon(Icons.travel_explore_rounded, size: 20),
                  label: const Text('Look in them'),
                ),
              ),
            ),
            SliverList.list(
              children: [
                for (final extension in hidden)
                  if (matches(extension.manifest))
                    _InstalledRow(extension, key: ValueKey(extension.id)),
              ],
            ),
          ],
          if (shown.isEmpty &&
              !showsHidden &&
              words.isEmpty &&
              !_groups.contains(_Group.others) &&
              !unfiltered)
            SliverToBoxAdapter(
              child: MessageView(
                icon: Icons.done_all_rounded,
                title: _groups.contains(_Group.installed)
                    ? 'Nothing is installed yet'
                    : 'Everything is up to date',
              ),
            ),
          if (unfiltered || _groups.contains(_Group.others))
            for (final repository in repositories)
              _RepositorySection(
                repository,
                available: available[repository.url] ?? const [],
                fitting: fitting[repository.url] ?? const [],
                type: type,
                searching: words.isNotEmpty,
              ),
          const SliverToBoxAdapter(child: BottomClearance()),
        ],
      ),
    );
  }
}

/// What the list can be narrowed down to, one or several.
enum _Group {
  installed('Installed'),
  updates('Needs update'),
  others('Not installed'),
  hidden('Hidden');

  const _Group(this.label);

  final String label;
}

/// Codes to filter by. A source in all languages fits every one of them.
Iterable<String> _languagesOf(SourceManifest manifest) =>
    (manifest.languages.isEmpty ? [manifest.language] : manifest.languages)
        .where((code) => code != 'all');

bool _speaks(SourceManifest manifest, List<String> languages) =>
    languages.isEmpty ||
    _languagesOf(manifest).isEmpty ||
    _languagesOf(manifest).any(languages.contains);

/// The way to what needs no extension.
class _LocalSources extends StatelessWidget {
  const _LocalSources();

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 0),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: const ExtensionBadge(localManifest),
      title: const Text('Local sources'),
      titleTextStyle: Theme.of(context).textTheme.titleMedium,
      subtitle: const Text('Anime and manga files on this device'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(Routes.files),
    ),
  );
}

/// Says that extensions wait on the other side of the switch.
class _OtherUpdates extends ConsumerWidget {
  const _OtherUpdates(this.type, this.count);

  final MediaType type;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final other = MediaType.values.firstWhere((one) => one != type);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => ref.change(Settings.mediaType, other),
          icon: const Icon(Icons.system_update_alt_rounded, size: 18),
          label: Text(
            '$count ${count == 1 ? 'needs' : 'need'} an update '
            'under ${other.name}',
          ),
        ),
      ),
    );
  }
}

class _UpdateAll extends ConsumerStatefulWidget {
  const _UpdateAll(this.installed, this.updates);

  final List<InstalledExtension> installed;
  final Map<String, ExtensionListing> updates;

  @override
  ConsumerState<_UpdateAll> createState() => _UpdateAllState();
}

class _UpdateAllState extends ConsumerState<_UpdateAll> {
  var _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    var left = 0;
    for (final extension in widget.installed) {
      final update = widget.updates[extension.id];
      if (update == null) continue;
      // One that wants more than before is for the person to look at.
      if (!isQuietUpdate(extension.manifest, update.manifest)) {
        left++;
        continue;
      }
      try {
        await installUpdate(ref, extension, update);
      } on SourceException {
        left++;
      }
      if (!mounted) return;
    }
    setState(() => _busy = false);
    showMessageOn(
      messenger,
      left == 0
          ? 'Your extensions are up to date'
          : '$left of them ${left == 1 ? 'needs' : 'need'} a closer look',
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
    child: FilledButton.icon(
      onPressed: _busy ? null : _run,
      icon: const Icon(Icons.system_update_alt_rounded, size: 20),
      label: Text(_busy ? 'Updating…' : 'Update all ${widget.updates.length}'),
    ),
  );
}

class _InstalledRow extends ConsumerWidget {
  const _InstalledRow(this.extension, {super.key});

  final InstalledExtension extension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(allNewUpdatesProvider)[extension.id];
    return ExtensionTile(
      manifest: extension.manifest,
      language: extension.language,
      dimmed: !extension.enabled,
      isPrivate: idsIn(ref.setting(Settings.privateExtensions))
          .contains(extension.id),
      isDirect: idsIn(ref.setting(Settings.directExtensions))
          .contains(extension.id),
      rating: ratingSaid(ref, extension.id),
      onTap: () => Routes.openExtension(context, extension.id),
      isPinned: idsIn(ref.setting(Settings.pinnedExtensions))
          .contains(extension.id),
      newVersion: update?.manifest.version,
      standing: ref.watch(standingProvider(extension.id)),
      onLongPress: () => showExtensionActions(context, extension),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (update != null)
            FilledButton.tonal(
              onPressed: () => showExtensionUpdate(context, extension, update),
              child: const Text('Update'),
            )
          else if (extension.enabled)
            IconButton(
              tooltip: 'Look in ${extension.manifest.name}',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => context.push(Routes.findIn(extension.id)),
            ),
          IconButton(
            tooltip: 'More for ${extension.manifest.name}',
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () => showExtensionActions(context, extension),
          ),
        ],
      ),
    );
  }
}

/// What a repository offers, as a sliver.
class _RepositorySection extends ConsumerWidget {
  const _RepositorySection(
    this.repository, {
    required this.available,
    required this.fitting,
    required this.type,
    required this.searching,
  });

  final Repository repository;

  final MediaType type;

  /// Whether [fitting] is narrowed down to some words.
  final bool searching;

  /// What is not installed, and those of it in the person's languages.
  final List<ExtensionListing> available;
  final List<ExtensionListing> fitting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(repositoryIndexProvider(repository.url));
    final fold = 'repository ${repository.url}'.replaceAll(',', '');
    final open = isFoldOpen(ref, fold);
    Widget note(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
    final Widget? message = switch (index) {
      AsyncValue(:final error?, isLoading: false) => Row(
        children: [
          Expanded(child: note(errorMessage(error))),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(repositoryIndexProvider(repository.url)),
              child: const Text('Try again'),
            ),
          ),
        ],
      ),
      AsyncValue(value: RepositoryIndex(:final extensions)) =>
        extensions.isEmpty
            ? note('This repository is empty.')
            : available.isEmpty
            ? note('Everything here is installed.')
            : fitting.isNotEmpty
            ? null
            : note(
                searching
                    ? 'Nothing here fits what you are looking for.'
                    : !available.any(
                        (listing) => listing.manifest.types.contains(type),
                      )
                    ? 'Nothing else here for ${type.name}.'
                    : 'Nothing else here in the languages you chose.',
              ),
      _ => const Padding(
        padding: EdgeInsets.all(gutter),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionTitle(
            repository.name,
            // What somebody looks for is never folded away.
            open: searching ? null : open,
            onFold: searching ? null : () => toggleFold(ref, fold),
            trailing: RepositoryMenu(repository),
          ),
        ),
        if (message != null)
          SliverToBoxAdapter(child: message)
        else
          SliverList.builder(
            itemCount: open || searching ? fitting.length : 0,
            itemBuilder: (_, index) {
              final listing = fitting[index];
              return ExtensionTile(
                key: ValueKey(listing.manifest.id),
                manifest: listing.manifest,
                standing: standingOf(listing.manifest),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SiteButton(listing.manifest),
                    if (listing.manifest.isSupported)
                      InstallButton(
                        listing: listing,
                        repositoryUrl: repository.url,
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
