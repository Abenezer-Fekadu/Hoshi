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
import 'extension_providers.dart';
import 'extension_updates.dart';
import 'extension_widgets.dart';
import 'repositories_sheet.dart';

class ExtensionsPage extends ConsumerStatefulWidget {
  const ExtensionsPage({super.key});

  @override
  ConsumerState<ExtensionsPage> createState() => _ExtensionsPageState();
}

class _ExtensionsPageState extends ConsumerState<ExtensionsPage> {
  /// Shows only extensions with this language. Null shows them all.
  String? _language;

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
                          const _MyFiles(),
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
                    : _content(installed, repositories),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The languages to choose from, of what is not installed yet.
  List<String> _languages(
    List<InstalledExtension> installed,
    List<Repository> repositories,
  ) {
    final here = {for (final extension in installed) extension.id};
    return {
      for (final repository in repositories)
        for (final listing
            in ref
                    .watch(repositoryIndexProvider(repository.url))
                    .value
                    ?.extensions ??
                const <ExtensionListing>[])
          if (!here.contains(listing.manifest.id))
            ..._languagesOf(listing.manifest),
    }.toList()..sort((a, b) => languageName(a).compareTo(languageName(b)));
  }

  Widget _content(
    List<InstalledExtension> installed,
    List<Repository> repositories,
  ) {
    final updates = ref.watch(newUpdatesProvider);
    final languages = _languages(installed, repositories);
    final language = languages.contains(_language) ? _language : null;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(repositoryIndexProvider),
      child: ListView(
        padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
        children: [
          const _MyFiles(),
          if (installed.isNotEmpty)
            SectionTitle(
              'Installed',
              trailing: TextButton.icon(
                onPressed: () => context.push(Routes.sources),
                icon: const Icon(Icons.travel_explore_rounded, size: 20),
                label: const Text('Browse them'),
              ),
            ),
          if (updates.length > 1) _UpdateAll(installed, updates),
          for (final extension in installed) _InstalledRow(extension),
          if (languages.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final code in [null, ...languages])
                    ChoiceChip(
                      label: Text(code == null ? 'All' : languageName(code)),
                      selected: code == language,
                      onSelected: (_) => setState(() => _language = code),
                    ),
                ],
              ),
            ),
          for (final repository in repositories)
            _RepositorySection(
              repository,
              installedIds: {for (final extension in installed) extension.id},
              language: language,
            ),
        ],
      ),
    );
  }
}

/// Codes to filter by. A source in all languages fits every one of them.
Iterable<String> _languagesOf(SourceManifest manifest) =>
    (manifest.languages.isEmpty ? [manifest.language] : manifest.languages)
        .where((code) => code != 'all');

bool _speaks(SourceManifest manifest, String? language) =>
    language == null ||
    _languagesOf(manifest).isEmpty ||
    _languagesOf(manifest).contains(language);

/// The way to manga that needs no extension.
class _MyFiles extends StatelessWidget {
  const _MyFiles();

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 0),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: const ExtensionBadge(localManifest),
      title: const Text('My files'),
      titleTextStyle: Theme.of(context).textTheme.titleMedium,
      subtitle: const Text('Manga on this device, no extension needed'),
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
  const _InstalledRow(this.extension);

  final InstalledExtension extension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(newUpdatesProvider)[extension.id];
    return ExtensionTile(
      manifest: extension.manifest,
      language: extension.language,
      dimmed: !extension.enabled,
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

class _RepositorySection extends ConsumerWidget {
  const _RepositorySection(
    this.repository, {
    required this.installedIds,
    required this.language,
  });

  final Repository repository;
  final Set<String> installedIds;
  final String? language;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(repository.name),
        switch (index) {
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
          AsyncValue(value: RepositoryIndex(:final extensions)) => _available([
            for (final listing in extensions)
              if (!listing.manifest.isAdult || ref.setting(Settings.showAdult))
                listing,
          ], note),
          _ => const Padding(
            padding: EdgeInsets.all(gutter),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }

  Widget _available(
    List<ExtensionListing> extensions,
    Widget Function(String) note,
  ) {
    final available = [
      for (final listing in extensions)
        if (!installedIds.contains(listing.manifest.id)) listing,
    ];
    if (extensions.isEmpty) return note('This repository is empty.');
    if (available.isEmpty) return note('Everything here is installed.');
    if (!available.any((l) => _speaks(l.manifest, language))) {
      return note('Nothing here in ${languageName(language!)}.');
    }
    return Column(
      children: [
        for (final listing in available)
          if (_speaks(listing.manifest, language))
            ExtensionTile(
              manifest: listing.manifest,
              trailing: listing.manifest.isSupported
                  ? InstallButton(
                      listing: listing,
                      repositoryUrl: repository.url,
                    )
                  : const Text('Needs another version of Hoshi'),
            ),
      ],
    );
  }
}
