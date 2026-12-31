import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router.dart';
import '../../../core/haptics.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/updates/updates.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/motion.dart';
import '../../about/words.dart';
import '../../about/words_page.dart';
import '../../updates/version_tile.dart';
import '../settings_widgets.dart';

class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final version = ref.watch(appVersionProvider).value;
    void open(String address) =>
        launchUrl(Uri.parse(address), mode: LaunchMode.externalApplication);
    return SettingsScaffold(
      title: 'About',
      children: [
        const SizedBox(height: 12),
        const _Star(),
        const SizedBox(height: 16),
        Text('Hoshi', style: theme.textTheme.headlineMedium),
        Text(
          'Anime and manga in one place',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        SettingsSection('This version', [
          const VersionTile(),
          LinkRow(
            'Release notes',
            subtitle: 'What changed in each version',
            onTap: () => context.push(Routes.releases),
          ),
          const ToggleRow(
            Settings.checkForUpdates,
            'Look for updates automatically',
          ),
        ]),
        SettingsSection('Help', [
          LinkRow('How does this work?', onTap: () => _explain(context)),
          LinkRow(
            AboutTopic.questions.title,
            subtitle: 'When something does not do what you expect',
            onTap: () => context.push(Routes.about(AboutTopic.questions)),
          ),
          LinkRow(
            'Report a problem',
            subtitle: 'Opens GitHub',
            icon: Icons.open_in_new_rounded,
            onTap: () => open('$sourceCode/issues'),
          ),
        ]),
        SettingsSection(
          'Behind the app',
          [
            for (final topic in const [
              AboutTopic.support,
              AboutTopic.developer,
              AboutTopic.privacy,
              AboutTopic.disclaimer,
            ])
              LinkRow(
                topic.title,
                onTap: () => context.push(Routes.about(topic)),
              ),
            LinkRow(
              'Source code',
              icon: Icons.open_in_new_rounded,
              onTap: () => open(sourceCode),
            ),
            LinkRow(
              'Open source licences',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Hoshi',
                applicationVersion: '${version ?? ''}',
              ),
            ),
          ],
          note:
              'Facts about titles come from AniList. Hoshi hosts nothing and '
              'is not affiliated with AniList, MyAnimeList or any site an '
              'extension contacts.',
        ),
      ],
    );
  }

  void _explain(BuildContext context) => showFloatingSheet<void>(
    context,
    title: 'How does this work?',
    icon: Icons.lightbulb_rounded,
    builder: (_) => const SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Text(
            'AniList knows about anime and manga. It keeps your list too, or '
            'MyAnimeList does. Extensions bring the episodes and chapters from other sites.',
          ),
          Text(
            'When you open a title, Hoshi looks for it with your extension. '
            'If it picks the wrong one, choose “Wrong title?” and point out '
            'the right one.',
          ),
          Text(
            'When you finish an episode or chapter, your list is updated. '
            'Without a connection, that happens later. You can also change '
            'your list by hand at any time.',
          ),
          Text(
            'Hoshi hosts nothing and comes with no sites. What an extension '
            'shows comes from the site it was made for.',
          ),
        ],
      ),
    ),
  );
}

/// The sign of the app. There is more to it.
class _Star extends StatefulWidget {
  const _Star();

  @override
  State<_Star> createState() => _StarState();
}

class _StarState extends State<_Star> {
  static const _needed = 7;

  var _taps = 0;

  void _tap() {
    Haptics.choose();
    setState(() => _taps++);
    if (_taps % _needed == 0) context.push(Routes.sky).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: _tap,
        child: AnimatedRotation(
          turns: _taps / 8,
          duration: Motion.of(context, Motion.glide),
          curve: Motion.spring,
          child: Container(
            width: 92,
            height: 92,
            decoration: ShapeDecoration(
              color: colors.primary,
              shape: const StarBorder(
                points: 8,
                innerRadiusRatio: .82,
                pointRounding: .5,
                valleyRounding: .5,
              ),
            ),
            child: Icon(Icons.star_rounded, size: 48, color: colors.onPrimary),
          ),
        ),
      ),
    );
  }
}
