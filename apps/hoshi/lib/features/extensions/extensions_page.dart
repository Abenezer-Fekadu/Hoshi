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
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import 'arrange_extensions.dart';
import 'extension_providers.dart';
import 'extension_updates.dart';
import 'extension_widgets.dart';
import 'language_sheet.dart';
import 'repositories_sheet.dart';
import 'repository_actions.dart';

class ExtensionsPage extends ConsumerStatefulWidget {
  const ExtensionsPage({super.key});

  @override
  ConsumerState<ExtensionsPage> createState() => _ExtensionsPageState();
}

class _ExtensionsPageState extends ConsumerState<ExtensionsPage> {
  /// What to show. Nothing chosen shows it all.
  final _groups = <_Group>{};

  final _search = TextEditingController();

  /// Only extensions for these. Null is for both.
  MediaType? _type;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final installed = ref.watch(installedExtensionsProvider);
    final repositories = ref.watch(repositoriesProvider);
    void manage() => showRepositories(context);

    return PageColumn(
      child: Column(
        children: [
          PageHeader(
            title: 'Extensions',
            trailing: TextButton.icon(
              onPressed: manage,
              icon: const Icon(Icons.dns_outlined, size: 20),
              label: const Text('Repositories'),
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
                          _finder(),
                          Expanded(child: _content(installed, repositories)),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The search and the choice between anime and manga. They stay in place, as
  /// the list below can be very long.
  Widget _finder() => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
    child: Column(
      spacing: 10,
      children: [
        TextField(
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
        PillSwitch<MediaType?>(
          options: const {
            null: 'All',
            MediaType.anime: 'Anime',
            MediaType.manga: 'Manga',
          },
          optionWidth: 100,
          value: _type,
          onChanged: (type) => setState(() => _type = type),
        ),
      ],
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
    List<InstalledExtension> installed,
    List<Repository> repositories,
  ) {
    final updates = ref.watch(newUpdatesProvider);
    final available = _available(installed, repositories);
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
        (_type == null || manifest.types.contains(_type)) &&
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
    };
    final everything = _groups.isEmpty;
    final shown = [
      for (final extension in installed)
        if (matches(extension.manifest) &&
            (everything ||
                _groups.contains(_Group.installed) ||
                (_groups.contains(_Group.updates) &&
                    updates.containsKey(extension.id))))
          extension,
    ];
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(repositoryIndexProvider),
      // Built as it is scrolled to: repositories can have thousands.
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverList.list(
            children: [
              if (installed.isNotEmpty) _FindInside(_search.text.trim(), _type),
              if (words.isEmpty && _type != MediaType.anime)
                const _LocalSources(),
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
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
                      FilterChip(
                        label: Text('${group.label} ${counts[group]}'),
                        selected: _groups.contains(group),
                        onSelected: (on) => setState(
                          () => on ? _groups.add(group) : _groups.remove(group),
                        ),
                      ),
                  ],
                ),
              ),
              if (shown.isNotEmpty)
                SectionTitle(
                  'Installed',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (installed.length > 1)
                        IconButton(
                          tooltip: 'Change the order',
                          icon: const Icon(Icons.swap_vert_rounded),
                          onPressed: () => arrangeExtensions(context),
                        ),
                    ],
                  ),
                ),
              if (shown.isNotEmpty && updates.length > 1)
                _UpdateAll(installed, updates),
            ],
          ),
          SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (_, index) =>
                _InstalledRow(shown[index], key: ValueKey(shown[index].id)),
          ),
          if (shown.isEmpty &&
              words.isEmpty &&
              !_groups.contains(_Group.others) &&
              !everything)
            SliverToBoxAdapter(
              child: MessageView(
                icon: Icons.done_all_rounded,
                title: _groups.contains(_Group.installed)
                    ? 'Nothing is installed yet'
                    : 'Everything is up to date',
              ),
            ),
          if (everything || _groups.contains(_Group.others))
            for (final repository in repositories)
              _RepositorySection(
                repository,
                available: available[repository.url] ?? const [],
                fitting: fitting[repository.url] ?? const [],
                searching: words.isNotEmpty || _type != null,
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
  others('Not installed');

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

/// The way to the other search: for titles, inside all that is installed.
class _FindInside extends ConsumerWidget {
  const _FindInside(this.words, this.type);

  final String words;
  final MediaType? type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      color: colors.primaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        textColor: colors.onPrimaryContainer,
        iconColor: colors.onPrimaryContainer,
        leading: const SizedBox.square(
          dimension: 44,
          child: Icon(Icons.travel_explore_rounded, size: 28),
        ),
        title: Text(
          words.isEmpty ? 'Find a title' : 'Find the title “$words”',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        subtitle: const Text('Inside all your extensions'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (type case final type?) ref.change(Settings.mediaType, type);
          context.push(Routes.findInside(words));
        },
      ),
    );
  }
}

/// The way to manga that needs no extension.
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
      subtitle: const Text('Manga files on this device'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(Routes.files),
    ),
  );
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
    final update = ref.watch(newUpdatesProvider)[extension.id];
    return ExtensionTile(
      manifest: extension.manifest,
      language: extension.language,
      dimmed: !extension.enabled,
      isPrivate: idsIn(ref.setting(Settings.privateExtensions))
          .contains(extension.id),
      onTap: () => context.go(Routes.extension(extension.id)),
      trailing: update == null
          ? const Icon(Icons.chevron_right)
          : FilledButton.tonal(
              onPressed: () => showExtensionUpdate(context, extension, update),
              child: const Text('Update'),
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
    required this.searching,
  });

  final Repository repository;

  /// Whether [fitting] is narrowed down to some words or a kind.
  final bool searching;

  /// What is not installed, and those of it in the person's languages.
  final List<ExtensionListing> available;
  final List<ExtensionListing> fitting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(repositoryIndexProvider(repository.url));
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
            trailing: RepositoryMenu(repository),
          ),
        ),
        if (message != null)
          SliverToBoxAdapter(child: message)
        else
          SliverList.builder(
            itemCount: fitting.length,
            itemBuilder: (_, index) {
              final listing = fitting[index];
              return ExtensionTile(
                key: ValueKey(listing.manifest.id),
                manifest: listing.manifest,
                trailing: listing.manifest.isSupported
                    ? InstallButton(
                        listing: listing,
                        repositoryUrl: repository.url,
                      )
                    : const Text('Needs another version of Hoshi'),
              );
            },
          ),
      ],
    );
  }
}
