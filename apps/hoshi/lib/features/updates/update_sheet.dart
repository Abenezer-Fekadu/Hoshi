import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/preferences/preferences.dart';
import '../../core/updates/release.dart';
import '../../core/updates/updates.dart';
import '../../core/widgets/floating_sheet.dart';
import 'notes_view.dart';

/// After an update, says what changed since the version that ran before.
/// Otherwise looks for a new version and mentions each one once.
Future<void> announceUpdates(BuildContext context, WidgetRef ref) async {
  final version = await ref.read(appVersionProvider.future);
  if (!context.mounted) return;
  final preferences = ref.read(preferencesProvider);
  final change = ref.read(preferencesProvider.notifier);
  final last = preferences.get(Settings.lastVersion).isEmpty
      ? version
      : Version.parse(preferences.get(Settings.lastVersion));
  if (preferences.get(Settings.lastVersion).isEmpty) {
    await change.set(Settings.lastVersion, '$version');
  }
  if (!preferences.get(Settings.checkForUpdates)) return;

  final check = ref.read(updateCheckProvider.notifier);
  await check.check(onlyIfOld: true);
  if (!context.mounted) return;
  // Not in the middle of an episode. It is tried again on the next return.
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final releases = ref.read(updateCheckProvider).releases;
  if (releases == null) return;

  if (version != last) {
    await change.set(Settings.lastVersion, '$version');
    final changes = releasesBetween(releases, after: last, upTo: version);
    if (changes.isNotEmpty && context.mounted) {
      await showFloatingSheet<void>(
        context,
        title: 'Hoshi is now $version',
        subtitle: 'Here is what changed',
        icon: Icons.celebration_rounded,
        builder: (_) => _Notes(changes),
      );
    }
    return;
  }

  final newest = ref.read(newReleaseProvider);
  if (newest == null ||
      '${newest.version}' == preferences.get(Settings.announcedVersion)) {
    return;
  }
  await change.set(Settings.announcedVersion, '${newest.version}');
  if (context.mounted) await showUpdate(context, newest);
}

/// Shows what [release] and any skipped versions change, and installs it.
Future<void> showUpdate(BuildContext context, Release release) =>
    showFloatingSheet<void>(
      context,
      title: 'Hoshi ${release.version} is here',
      icon: Icons.rocket_launch_rounded,
      builder: (_) => _Update(release),
    );

class _Update extends ConsumerWidget {
  const _Update(this.release);

  final Release release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = ref.watch(appVersionProvider).value ?? Version.none;
    final releases = ref.watch(updateCheckProvider).releases ?? [release];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'You have $installed',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Flexible(
          child: _Notes(
            releasesBetween(releases, after: installed, upTo: release.version),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: UpdateButton(release),
        ),
      ],
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes(this.releases);

  final List<Release> releases;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 28,
      children: [for (final release in releases) ReleaseNotes(release)],
    ),
  );
}

/// Downloads and installs [release], or opens its page where the app cannot
/// install itself.
class UpdateButton extends ConsumerWidget {
  const UpdateButton(this.release, {super.key});

  final Release release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final package = release.package;
    if (package == null || !ref.watch(canInstallProvider)) {
      final file = release.download;
      return FilledButton.icon(
        onPressed: () => launchUrl(
          file ?? release.page,
          mode: LaunchMode.externalApplication,
        ),
        icon: Icon(
          file == null ? Icons.open_in_new_rounded : Icons.download_rounded,
          size: 20,
        ),
        label: Text(
          file == null ? 'Open the download page' : 'Download the new version',
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final change = ref.read(installProvider.notifier);
    final megabytes = (package.size / 1e6).ceil();
    return switch (ref.watch(installProvider)) {
      InstallDownloading(:final progress) => Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          Text(
            progress < 1
                ? 'Downloading, ${(progress * 100).floor()}% of $megabytes MB'
                : 'Checking the download',
          ),
          Text(
            'You can go on with something else meanwhile.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          TextButton(onPressed: change.stop, child: const Text('Stop')),
        ],
      ),
      InstallReady(:final version, :final error)
          when version == release.version =>
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              error ??
                  'It is downloaded. Install it now, or whenever you like.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: error == null ? colors.onSurfaceVariant : colors.error,
              ),
            ),
            FilledButton.icon(
              onPressed: change.install,
              icon: const Icon(Icons.install_mobile_rounded, size: 20),
              label: const Text('Install'),
            ),
            TextButton(
              onPressed: change.remove,
              child: const Text('Delete the download'),
            ),
          ],
        ),
      InstallReady() => _start(null, colors, megabytes, change),
      InstallIdle(:final error) => _start(error, colors, megabytes, change),
    };
  }

  Widget _start(
    String? error,
    ColorScheme colors,
    int megabytes,
    InstallNotifier change,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      if (error != null) Text(error, style: TextStyle(color: colors.error)),
      FilledButton.icon(
        onPressed: () => change.start(release),
        icon: const Icon(Icons.download_rounded, size: 20),
        label: Text(error == null ? 'Update ($megabytes MB)' : 'Try again'),
      ),
    ],
  );
}
