import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/widgets/motion.dart';
import '../settings/settings_widgets.dart';
import 'words.dart';

enum AboutTopic {
  support('Support us', Icons.favorite_rounded),
  developer('Developer', Icons.code_rounded),
  questions('Questions and answers', Icons.help_rounded),
  privacy('Privacy policy', Icons.shield_rounded),
  disclaimer('Disclaimer', Icons.gavel_rounded);

  const AboutTopic(this.title, this.icon);

  final String title;
  final IconData icon;
}

class WordsPage extends StatelessWidget {
  const WordsPage(this.topic, {super.key});

  final AboutTopic topic;

  @override
  Widget build(BuildContext context) => SettingsScaffold(
    title: topic.title,
    children: switch (topic) {
      AboutTopic.support => _support(context),
      AboutTopic.developer => _developer(context),
      AboutTopic.questions => [const _Questions()],
      AboutTopic.privacy => _parts(context, privacyPolicy),
      AboutTopic.disclaimer => _parts(context, disclaimer),
    },
  );

  List<Widget> _parts(BuildContext context, List<Part> parts) {
    final theme = Theme.of(context);
    return [
      for (final (index, part) in parts.indexed)
        Entrance(
          index: index,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Text(part.title, style: theme.textTheme.titleMedium),
                    Text(part.text, style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Last changed on $wordsFrom',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ];
  }

  static void _open(String address) => launchUrl(
    Uri.parse(address),
    mode: LaunchMode.externalApplication,
  ).ignore();

  List<Widget> _support(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return [
      const SizedBox(height: 8),
      Entrance(
        child: Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.favorite_rounded,
            size: 44,
            color: colors.onPrimaryContainer,
          ),
        ),
      ),
      const SizedBox(height: 16),
      Text('Thank you for being here', style: theme.textTheme.headlineSmall),
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 6, 32, 0),
        child: Text(
          'Hoshi is free, has no ads and learns nothing about you. It is made '
          'in spare time, and grows with the people who use it.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
      SettingsSection('Help without money', [
        for (final (title, note, address) in const [
          (
            'Give it a star',
            'Helps others to find Hoshi at GitHub',
            sourceCode,
          ),
          (
            'Tell us what is wrong',
            'A good report is worth a lot',
            '$sourceCode/issues',
          ),
          (
            'Write an extension',
            'For a site that lets apps use what it has',
            '$sourceCode/blob/main/docs/writing-extensions.md',
          ),
        ])
          LinkRow(
            title,
            subtitle: note,
            icon: Icons.open_in_new_rounded,
            onTap: () => _open(address),
          ),
      ]),
      SettingsSection('Support us with money', [
        if (supportLinks.isEmpty)
          const ListTile(
            leading: Icon(Icons.hourglass_empty_rounded),
            title: Text('Nothing here yet'),
            subtitle: Text('Ways to do that may come later'),
          )
        else
          for (final (:title, :address) in supportLinks)
            LinkRow(
              title,
              icon: Icons.open_in_new_rounded,
              onTap: () => _open(address),
            ),
      ]),
    ];
  }

  List<Widget> _developer(BuildContext context) {
    final theme = Theme.of(context);
    const open = _open;
    return [
      const SizedBox(height: 8),
      CircleAvatar(
        radius: 44,
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Text(
          developer[0],
          style: theme.textTheme.displaySmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(developer, style: theme.textTheme.headlineSmall),
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 4, 32, 0),
        child: Text(
          'Makes Hoshi and the Lumen Player inside it, to learn how apps with '
          'many sources work.',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
      SettingsSection('Get in touch', [
        LinkRow(
          'Profile at GitHub',
          subtitle: 'Other projects',
          icon: Icons.open_in_new_rounded,
          onTap: () => open('https://github.com/$developer'),
        ),
        LinkRow(
          'Report a problem or wish for something',
          icon: Icons.open_in_new_rounded,
          onTap: () => open('$sourceCode/issues'),
        ),
      ]),
      SettingsSection('Join in', [
        LinkRow(
          'Source code',
          subtitle: 'All of Hoshi is open',
          icon: Icons.open_in_new_rounded,
          onTap: () => open(sourceCode),
        ),
        LinkRow(
          'Write an extension',
          subtitle: 'How they are made',
          icon: Icons.open_in_new_rounded,
          onTap: () => open('$sourceCode/blob/main/docs/writing-extensions.md'),
        ),
      ]),
    ];
  }
}

class _Questions extends StatelessWidget {
  const _Questions();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: gutter),
    child: Card(
      child: Column(
        children: [
          for (final question in questions)
            ExpansionTile(
              shape: const Border(),
              title: Text(question.title),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  question.text,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}
