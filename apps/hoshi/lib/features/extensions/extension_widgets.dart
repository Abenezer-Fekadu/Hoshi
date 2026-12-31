import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/local/local_source.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/remote_image.dart';
import '../web/web_page.dart' show openWebPage;
import 'extension_providers.dart';
import 'extension_standing.dart';
import 'language_sheet.dart';

/// "Anime and manga"
String typesLabel(SourceManifest manifest) {
  final text = manifest.types.map((type) => type.name).join(' and ');
  return text[0].toUpperCase() + text.substring(1);
}

/// "Français" or "6 languages"
String languagesLabel(SourceManifest manifest) =>
    switch (manifest.languages.length) {
      0 when manifest.language == 'all' => 'Many languages',
      0 => languageName(manifest.language),
      1 => languageName(manifest.languages.single),
      final count => '$count languages',
    };

/// What an extension looks like: its picture or a letter, always on the same
/// tile, as their makers draw them in every shape and size. With a mark for
/// whether it has anime, manga or both.
class ExtensionBadge extends StatelessWidget {
  const ExtensionBadge(
    this.manifest, {
    super.key,
    this.size = 44,
    this.marked = true,
  });

  final SourceManifest manifest;
  final double size;

  /// Whether to say what it has, which is clear among others for the same.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final local = manifest.id == localSourceId;
    final own = _colorOf(manifest.id, colors.brightness);
    // Stands out from a card and from a coloured one alike.
    final tile = Color.alphaBlend(
      colors.primary.withValues(alpha: .07),
      colors.surfaceContainerHighest,
    );
    final letter = Center(
      child: local
          ? Icon(Icons.folder_rounded, size: size * .54, color: colors.primary)
          : Text(
              (manifest.icon ?? manifest.name).characters.first,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: own,
                fontSize: size * .5,
                height: 1.1,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
    final picture = switch (manifest) {
      SourceManifest(:final image?) => MemoryImage(image) as ImageProvider,
      SourceManifest(:final imageUrl?) => remoteImageProvider(
        RemoteFile(imageUrl),
      ),
      _ => null,
    };
    final mark = size * .44;
    return Semantics(
      label: typesLabel(manifest),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: tile,
                borderRadius: BorderRadius.circular(size * .27),
                border: Border.all(
                  color: colors.onSurface.withValues(alpha: .08),
                ),
              ),
              child: switch (picture) {
                final picture? => Padding(
                  padding: EdgeInsets.all(size * .13),
                  child: Image(
                    image: ResizeImage(
                      picture,
                      width: (size * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                    ),
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    // The letter holds its place until it is there.
                    frameBuilder: (_, child, frame, atOnce) =>
                        frame != null || atOnce
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(size * .16),
                            child: child,
                          )
                        : letter,
                    errorBuilder: (_, _, _) => letter,
                  ),
                ),
                null => letter,
              },
            ),
            if (marked)
              Positioned(
                right: -size * .14,
                bottom: -size * .14,
                child: Container(
                  height: mark,
                  padding: EdgeInsets.symmetric(horizontal: mark * .16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(mark / 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final type in MediaType.values)
                        if (manifest.types.contains(type))
                          Icon(
                            type == MediaType.anime
                                ? Icons.play_circle_rounded
                                : Icons.menu_book_rounded,
                            size: mark * .72,
                            color: type == MediaType.anime
                                ? colors.primary
                                : colors.onSurface,
                          ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Always the same for an extension, so that people learn to know it.
  static Color _colorOf(String id, Brightness light) {
    final hue = id.codeUnits.fold(7, (sum, unit) => (sum * 31 + unit) % 360);
    return HSLColor.fromAHSL(
      1,
      hue.toDouble(),
      .55,
      light == Brightness.dark ? .78 : .34,
    ).toColor();
  }
}

class ExtensionTile extends StatelessWidget {
  const ExtensionTile({
    super.key,
    required this.manifest,
    this.trailing,
    this.onTap,
    this.dimmed = false,
    this.isPrivate = false,
    this.isDirect = false,
    this.rating,
    this.isPinned = false,
    this.newVersion,
    this.standing,
    this.onLongPress,
    this.language,
  });

  final SourceManifest manifest;

  /// The one that was chosen, if there is a choice.
  final String? language;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dimmed;

  /// Whether it leaves no trace.
  final bool isPrivate;

  /// Whether the pages of titles leave it out.
  final bool isDirect;

  /// What the person said about its titles. The extension comes first.
  final ContentRating? rating;
  final bool isPinned;

  /// The version of an update that waits.
  final int? newVersion;

  /// What is wrong with it, if anything.
  final Standing? standing;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dimmed ? .55 : 1,
    child: Card(
      margin: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        leading: ExtensionBadge(manifest),
        title: Row(
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                manifest.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (manifest.rating ?? rating case final rating?
                when rating != ContentRating.everyone)
              RatingMark(rating),
            if (isPinned)
              Icon(
                Icons.push_pin_rounded,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
                semanticLabel: 'Pinned',
              ),
            if (isPrivate)
              Icon(
                Icons.visibility_off_rounded,
                size: 17,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                semanticLabel: 'Incognito',
              ),
          ],
        ),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VersionMark(manifest.version, next: newVersion),
              if (standing case final standing?) StandingMark(standing),
              Text(
                [
                  if (dimmed)
                    'Switched off'
                  else if (isDirect)
                    'Not on title pages',
                  language == null
                      ? languagesLabel(manifest)
                      : languageName(language!),
                ].join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        trailing: trailing,
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    ),
  );
}

/// The version of an extension, and the [next] one if it is there.
class VersionMark extends StatelessWidget {
  const VersionMark(this.version, {super.key, this.next});

  final int version;
  final int? next;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isOld = next != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isOld ? colors.primaryContainer : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isOld ? 'v$version → v$next' : 'v$version',
        semanticsLabel: isOld
            ? 'Version $version, version $next is here'
            : 'Version $version',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: isOld ? colors.onPrimaryContainer : colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Who the titles of an extension are for, as the person said.
ContentRating? ratingSaid(WidgetRef ref, String id) =>
    ContentRating.values.asNameMap()[ref.setting(Settings.contentOf(id))];

/// Says that an extension has titles for adults.
class RatingMark extends StatelessWidget {
  const RatingMark(this.rating, {super.key});

  final ContentRating rating;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (back, front) = rating == ContentRating.adult
        ? (colors.errorContainer, colors.onErrorContainer)
        : (colors.secondaryContainer, colors.onSecondaryContainer);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        rating.label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: front, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// What is worth knowing about an extension, a line each.
class ExtensionFacts extends StatelessWidget {
  const ExtensionFacts(
    this.manifest, {
    super.key,
    this.repository,
    this.rating,
    this.onRate,
  });

  final SourceManifest manifest;

  /// What the person said about its titles, and how they can say it. Only for
  /// an extension that says nothing itself.
  final ContentRating? rating;
  final VoidCallback? onRate;

  /// Where it came from.
  final String? repository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final facts = [
      ('Has', typesLabel(manifest)),
      (
        'Content',
        (manifest.rating ?? rating)?.description ?? 'It does not say',
      ),
      (
        manifest.languages.length > 1 ? 'Languages' : 'Language',
        switch (manifest.languages) {
          [] => languageName(manifest.language),
          final several => fewLanguages(several),
        },
      ),
      ('Version', '${manifest.version}'),
      if (manifest.author case final author?) ('Made by', author),
      if (repository case final repository?) ('From', repository),
    ];
    return Column(
      spacing: 10,
      children: [
        for (final (name, value) in facts)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 100,
                child: Text(
                  name,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (name == 'Content' && manifest.rating == null)
                if (onRate case final onRate?)
                  InkWell(
                    onTap: onRate,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        rating == null ? 'Set it' : 'Change',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
      ],
    );
  }
}

/// Shows the site of an extension, to see what it has before installing it.
class SiteButton extends StatelessWidget {
  const SiteButton(this.manifest, {super.key});

  final SourceManifest manifest;

  @override
  Widget build(BuildContext context) => switch (manifest.site) {
    final site? => IconButton(
      tooltip: 'Look at the site of ${manifest.name}',
      icon: const Icon(Icons.public_rounded),
      onPressed: () => openWebPage(context, site),
    ),
    null => const SizedBox.shrink(),
  };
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
          onPressed: () => Routes.openExtension(page, manifest.id),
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
          ExtensionFacts(manifest),
          if (manifest.languages.length > 1)
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.translate_rounded),
                title: Text(languageName(_language ?? manifest.language)),
                subtitle: const Text('Language to use'),
                trailing: const Icon(Icons.expand_more_rounded),
                onTap: () async {
                  final chosen = await pickLanguage(
                    context,
                    title: '${manifest.name} in',
                    languages: mineFirst(manifest.languages, [?_language]),
                    current: _language,
                  );
                  if (chosen != null && mounted) {
                    setState(() => _language = chosen);
                  }
                },
              ),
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
