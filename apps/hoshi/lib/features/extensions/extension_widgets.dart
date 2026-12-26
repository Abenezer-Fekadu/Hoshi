import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'extension_providers.dart';

/// "Anime and manga"
String typesLabel(SourceManifest manifest) {
  final text = manifest.types.map((type) => type.name).join(' and ');
  return text[0].toUpperCase() + text.substring(1);
}

/// "Français" or "6 languages"
String languagesLabel(SourceManifest manifest) =>
    switch (manifest.languages.length) {
      0 when manifest.language == 'all' => 'many languages',
      0 => languageName(manifest.language),
      1 => languageName(manifest.languages.single),
      final count => '$count languages',
    };

class ExtensionBadge extends StatelessWidget {
  const ExtensionBadge(this.manifest, {super.key, this.size = 44});

  final SourceManifest manifest;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(size * .27),
      ),
      child: Text(
        (manifest.icon ?? manifest.name).characters.first,
        style: TextStyle(
          color: colors.primary,
          fontSize: size * .46,
          height: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class ExtensionTile extends StatelessWidget {
  const ExtensionTile({
    super.key,
    required this.manifest,
    this.trailing,
    this.onTap,
    this.dimmed = false,
    this.language,
  });

  final SourceManifest manifest;

  /// The one that was chosen, if there is a choice.
  final String? language;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dimmed;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dimmed ? .55 : 1,
    child: Card(
      margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: ExtensionBadge(manifest),
        title: Text(manifest.name),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        subtitle: Text(
          '${typesLabel(manifest)}, '
          '${language == null ? languagesLabel(manifest) : languageName(language!)}, '
          'version ${manifest.version}'
          '${manifest.isAdult ? ', 18+' : ''}',
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    ),
  );
}

/// Asks before installing an extension, and shows progress in place.
class InstallButton extends ConsumerStatefulWidget {
  const InstallButton({
    super.key,
    required this.listing,
    required this.repositoryUrl,
  });

  final ExtensionListing listing;
  final String repositoryUrl;

  @override
  ConsumerState<InstallButton> createState() => _InstallButtonState();
}

class _InstallButtonState extends ConsumerState<InstallButton> {
  var _busy = false;

  Future<void> _install() async {
    final manifest = widget.listing.manifest;
    final language = await showFloatingSheet<String>(
      context,
      title: 'Install ${manifest.name}?',
      icon: Icons.extension_rounded,
      builder: (_) => _InstallQuestion(
        manifest,
        manifest.settingsWith(
          const {},
          preferredLanguage: ref.read(contentLanguageProvider),
        )[SourceManifest.languageKey],
      ),
    );
    if (language == null || !mounted) return;
    setState(() => _busy = true);
    // The row holding this button goes away on success, so show the message
    // from the page around it.
    final page = Scaffold.of(context).context;
    final router = GoRouter.of(context);
    SnackBarAction? action;
    String message;
    try {
      await ref
          .read(extensionServiceProvider)
          .install(widget.listing, widget.repositoryUrl, language: language);
      message = '${manifest.name} is installed';
      // One that needs a key can do nothing before it has it.
      if (manifest.settings.any((setting) => setting.isSecret)) {
        action = SnackBarAction(
          label: 'Set up',
          onPressed: () => router.go(Routes.extension(manifest.id)),
        );
      }
    } on SourceException catch (error) {
      message = errorMessage(error);
    }
    if (page.mounted) showMessage(page, message, action: action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    onPressed: _busy ? null : _install,
    child: _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : const Text('Install'),
  );
}

/// Answers with the chosen language, or an empty text if there is no choice.
class _InstallQuestion extends StatefulWidget {
  const _InstallQuestion(this.manifest, this.language);

  final SourceManifest manifest;
  final String? language;

  @override
  State<_InstallQuestion> createState() => _InstallQuestionState();
}

class _InstallQuestionState extends State<_InstallQuestion> {
  late var _language = widget.language;

  @override
  Widget build(BuildContext context) {
    final manifest = widget.manifest;
    return SheetBody(
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _language ?? ''),
          child: const Text('Install'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          if (manifest.description != null) Text(manifest.description!),
          if (manifest.languages.length > 1)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final code in manifest.languages)
                  ChoiceChip(
                    label: Text(languageName(code)),
                    selected: code == _language,
                    onSelected: (_) => setState(() => _language = code),
                  ),
              ],
            ),
          HostList(HostPolicy.forManifest(manifest, const {})),
        ],
      ),
    );
  }
}

/// Says which sites an extension can contact.
class HostList extends StatelessWidget {
  const HostList(this.policy, {super.key});

  final HostPolicy policy;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.shield_outlined,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          policy.hosts.isEmpty
              ? 'It cannot contact any site.'
              : 'It can request pages only from ${policy.hosts.join(', ')}. '
                    'It cannot read your files or other extensions.',
        ),
      ),
    ],
  );
}
