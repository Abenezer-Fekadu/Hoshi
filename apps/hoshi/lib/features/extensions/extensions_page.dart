import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import 'extension_providers.dart';
import 'extension_widgets.dart';
import 'repositories_dialog.dart';

class ExtensionsPage extends ConsumerWidget {
  const ExtensionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = ref.watch(installedExtensionsProvider);
    final repositories = ref.watch(repositoriesProvider);
    void manage() => showRepositoriesDialog(context);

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
                    ? MessageView(
                        icon: Icons.extension_outlined,
                        title: 'Add a repository to begin',
                        message:
                            'A repository is a list of extensions. Add the '
                            'address of one and its extensions appear here.',
                        action: FilledButton(
                          onPressed: manage,
                          child: const Text('Add repository'),
                        ),
                      )
                    : _content(context, ref, installed, repositories),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    List<InstalledExtension> installed,
    List<Repository> repositories,
  ) => RefreshIndicator(
    onRefresh: () async => ref.invalidate(repositoryIndexProvider),
    child: ListView(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      children: [
        if (installed.isNotEmpty)
          SectionTitle(
            'Installed',
            trailing: TextButton.icon(
              onPressed: () => context.push(Routes.sources),
              icon: const Icon(Icons.travel_explore_rounded, size: 20),
              label: const Text('Browse them'),
            ),
          ),
        for (final extension in installed) _InstalledRow(extension),
        for (final repository in repositories)
          _RepositorySection(
            repository,
            installedIds: {for (final extension in installed) extension.id},
          ),
      ],
    ),
  );
}

class _InstalledRow extends ConsumerWidget {
  const _InstalledRow(this.extension);

  final InstalledExtension extension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(availableUpdatesProvider)[extension.id];
    return ExtensionTile(
      manifest: extension.manifest,
      dimmed: !extension.enabled,
      onTap: () => context.go(Routes.extension(extension.id)),
      trailing: update == null
          ? const Icon(Icons.chevron_right)
          : InstallButton(
              listing: update,
              repositoryUrl: extension.row.repositoryUrl,
              label: 'Update',
            ),
    );
  }
}

class _RepositorySection extends ConsumerWidget {
  const _RepositorySection(this.repository, {required this.installedIds});

  final Repository repository;
  final Set<String> installedIds;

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
          AsyncValue(value: RepositoryIndex(:final extensions)) => _available(
            extensions,
            note,
          ),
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
    return Column(
      children: [
        for (final listing in available)
          ExtensionTile(
            manifest: listing.manifest,
            trailing: listing.manifest.isSupported
                ? InstallButton(
                    listing: listing,
                    repositoryUrl: repository.url,
                    label: 'Install',
                    confirm: true,
                  )
                : const Text('Needs another version of Hoshi'),
          ),
      ],
    );
  }
}
