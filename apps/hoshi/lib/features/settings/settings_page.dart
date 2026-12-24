import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/progress_sync.dart';
import '../../core/tracking/source_match.dart';
import '../../core/updates/updates.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../accounts/account_avatar.dart';
import '../accounts/sign_in_sheet.dart';
import '../updates/version_tile.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    void change(AppPreferences Function(AppPreferences) update) =>
        ref.read(preferencesProvider.notifier).update(update);

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              children: [
                const PageHeader(title: 'Settings'),
                for (final tracker in ref.watch(trackersProvider))
                  _AccountCard(tracker),
                _Section('Appearance', [
                  _Choice(
                    title: 'Theme',
                    child: PillSwitch(
                      options: const {
                        ThemeMode.system: 'System',
                        ThemeMode.light: 'Light',
                        ThemeMode.dark: 'Dark',
                      },
                      value: preferences.themeMode,
                      onChanged: (mode) =>
                          change((p) => p.copyWith(themeMode: mode)),
                    ),
                  ),
                  _Choice(
                    title: 'Accent colour',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final accent in Accent.values)
                          _AccentButton(
                            accent,
                            selected: accent == preferences.accent,
                            onTap: () =>
                                change((p) => p.copyWith(accent: accent)),
                          ),
                      ],
                    ),
                  ),
                  _Choice(
                    title: 'Names of titles',
                    child: PillSwitch(
                      options: {
                        for (final language in TitleLanguage.values)
                          language: language.label,
                      },
                      optionWidth: 84,
                      value: preferences.titleLanguage,
                      onChanged: (language) =>
                          change((p) => p.copyWith(titleLanguage: language)),
                    ),
                  ),
                  _Choice(
                    title: 'Open the app on',
                    child: PillSwitch(
                      options: {
                        for (final page in StartPage.values) page: page.label,
                      },
                      optionWidth: 84,
                      value: preferences.startPage,
                      onChanged: (page) =>
                          change((p) => p.copyWith(startPage: page)),
                    ),
                  ),
                ]),
                _Section('Anime', [
                  const _SourceChoice(MediaType.anime),
                  const Divider(),
                  _layoutChoice(MediaType.anime, preferences, change),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Play the next episode automatically'),
                    value: preferences.autoplayNext,
                    onChanged: (value) =>
                        change((p) => p.copyWith(autoplayNext: value)),
                  ),
                ]),
                _Section('Manga', [
                  const _SourceChoice(MediaType.manga),
                  const Divider(),
                  _layoutChoice(MediaType.manga, preferences, change),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                    child: Row(
                      spacing: 10,
                      children: [
                        for (final mode in ReadingMode.values)
                          Expanded(
                            child: _ReadingModeCard(
                              mode,
                              selected: mode == preferences.readingMode,
                              onTap: () =>
                                  change((p) => p.copyWith(readingMode: mode)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                      preferences.readingMode.description,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ]),
                _Section('Data', [
                  ListTile(
                    title: const Text('Clear image cache'),
                    subtitle: const Text(
                      'Covers and pages are downloaded again when needed',
                    ),
                    onTap: () async {
                      await CachedNetworkImageProvider.defaultCacheManager
                          .emptyCache();
                      if (context.mounted) {
                        showMessage(context, 'Image cache cleared');
                      }
                    },
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Clear history'),
                    subtitle: const Text(
                      'Also forgets your place in every episode and chapter',
                    ),
                    onTap: () => _clearHistory(context, ref),
                  ),
                ]),
                _Section('Updates', [
                  const VersionTile(),
                  const Divider(),
                  ListTile(
                    title: const Text('Release notes'),
                    subtitle: const Text('What changed in each version'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(Routes.releases),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Look for updates automatically'),
                    value: preferences.checkForUpdates,
                    onChanged: (value) =>
                        change((p) => p.copyWith(checkForUpdates: value)),
                  ),
                ]),
                _Section('About', [
                  ListTile(
                    title: const Text('How does this work?'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _explain(context),
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Open source licences'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Hoshi',
                      applicationVersion:
                          '${ref.read(appVersionProvider).value ?? ''}',
                    ),
                  ),
                ]),
                const BottomClearance(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _layoutChoice(
    MediaType type,
    AppPreferences preferences,
    void Function(AppPreferences Function(AppPreferences)) change,
  ) => _Choice(
    title: type == MediaType.anime ? 'Show episodes as' : 'Show chapters as',
    child: PillSwitch(
      options: {for (final layout in UnitLayout.values) layout: layout.label},
      optionWidth: 84,
      value: preferences.layouts[type]!,
      onChanged: (layout) => change((p) => p.copyWith(layouts: {type: layout})),
    ),
  );

  void _explain(BuildContext context) => showFloatingSheet<void>(
    context,
    title: 'How does this work?',
    builder: (_) => const SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Text(
            'AniList knows about anime and manga, and keeps your list. '
            'Extensions bring the episodes and chapters from other sites.',
          ),
          Text(
            'When you open a title, Hoshi looks for it with your extension. '
            'If it picks the wrong one, choose “Wrong title?” and point out '
            'the right one.',
          ),
          Text(
            'When you finish an episode or chapter, your list is updated. '
            'Without a connection, that happens later.',
          ),
          Text(
            'Hoshi hosts nothing and comes with no sites. What an extension '
            'shows comes from the site it was made for.',
          ),
        ],
      ),
    ),
  );

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'Your place in every episode and chapter is forgotten. '
          'Your lists are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(libraryRepositoryProvider).clearHistory();
    if (context.mounted) showMessage(context, 'History cleared');
  }
}

/// Who is signed in at a tracker, and what the app may do there.
class _AccountCard extends ConsumerWidget {
  const _AccountCard(this.tracker);

  final Tracker tracker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(signInProvider(tracker.id)).value?.account;
    final waiting = ref.watch(pendingCountProvider).value ?? 0;
    final update = ref.watch(preferencesProvider.select((p) => p.updateLists));
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
      child: Card(
        child: AnimatedSize(
          duration: Motion.of(context, Motion.standard),
          curve: Motion.settle,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                leading: account == null
                    ? const CircleAvatar(
                        radius: 24,
                        child: Icon(Icons.person_rounded),
                      )
                    : AccountAvatar(account, size: 48),
                title: Text(account?.name ?? tracker.name),
                titleTextStyle: Theme.of(context).textTheme.titleMedium,
                subtitle: Text(
                  account == null
                      ? 'See and update your lists here'
                      : 'Connected to ${tracker.name}',
                ),
                trailing: account == null
                    ? FilledButton(
                        onPressed: () => showSignIn(context, tracker),
                        child: const Text('Connect'),
                      )
                    : TextButton(
                        onPressed: () => ref
                            .read(signInProvider(tracker.id).notifier)
                            .signOut(),
                        child: const Text('Sign out'),
                      ),
              ),
              if (account != null) ...[
                const Divider(),
                SwitchListTile(
                  title: const Text('Update my list as I watch and read'),
                  subtitle: waiting == 0
                      ? null
                      : Text(
                          '$waiting ${waiting == 1 ? 'title' : 'titles'} '
                          'waiting to be sent',
                        ),
                  value: update,
                  onChanged: (value) => ref
                      .read(preferencesProvider.notifier)
                      .update((p) => p.copyWith(updateLists: value)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The extension that new titles are looked for in.
class _SourceChoice extends ConsumerWidget {
  const _SourceChoice(this.type);

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(sourcesForProvider(type)).value ?? const [];
    final preferred = ref.watch(
      preferencesProvider.select((p) => p.sources[type]),
    );
    final chosen =
        sources.where((s) => s.id == preferred).firstOrNull ??
        sources.firstOrNull;
    return ListTile(
      title: const Text('Extension to look in first'),
      subtitle: Text(chosen?.manifest.name ?? 'None installed'),
      trailing: sources.isEmpty
          ? TextButton(
              onPressed: () => context.go(Routes.extensions),
              child: const Text('Get one'),
            )
          : sources.length == 1
          ? null
          : PopupMenuButton<String>(
              tooltip: 'Choose an extension',
              icon: const Icon(Icons.expand_more_rounded),
              onSelected: (id) => ref
                  .read(preferencesProvider.notifier)
                  .update((p) => p.copyWith(sources: {type: id})),
              itemBuilder: (_) => [
                for (final source in sources)
                  CheckedPopupMenuItem(
                    value: source.id,
                    checked: source.id == chosen?.id,
                    child: Text(source.manifest.name),
                  ),
              ],
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SectionTitle(title),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        child: Card(child: Column(children: children)),
      ),
    ],
  );
}

/// A title with a control beside it, or below it when space is short.
class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 10,
        spacing: 16,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyLarge),
          child,
        ],
      ),
    ),
  );
}

/// Shows with an arrow which way the pages move.
class _ReadingModeCard extends StatelessWidget {
  const _ReadingModeCard(
    this.mode, {
    required this.selected,
    required this.onTap,
  });

  final ReadingMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: 18,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.standard),
        curve: Motion.settle,
        height: 116,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Icon(
              switch (mode) {
                ReadingMode.rightToLeft => Icons.arrow_back_rounded,
                ReadingMode.leftToRight => Icons.arrow_forward_rounded,
                ReadingMode.vertical => Icons.arrow_downward_rounded,
              },
              size: 30,
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
            ),
            Text(
              mode.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton(
    this.accent, {
    required this.selected,
    required this.onTap,
  });

  final Accent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: IconButton(
        tooltip: accent.label,
        onPressed: onTap,
        icon: AnimatedContainer(
          duration: Motion.of(context, Motion.glide),
          curve: Motion.spring,
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(selected ? 10 : 15),
            color: accent.of(Theme.of(context).brightness),
          ),
          child: selected
              ? Icon(Icons.star_rounded, size: 20, color: colors.onPrimary)
              : null,
        ),
      ),
    );
  }
}
