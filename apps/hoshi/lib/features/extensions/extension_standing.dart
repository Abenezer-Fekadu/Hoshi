import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import 'extension_providers.dart';

/// What people should know about an extension before they count on it.
enum StandingKind {
  obsolete('Obsolete'),
  broken('Not working'),
  needsUpdate('Needs update'),
  outdated('Outdated'),
  needsApp('Needs newer Hoshi');

  const StandingKind(this.label);

  final String label;
}

typedef Standing = ({StandingKind kind, String note});

/// What its own makers say about [manifest]. Null when it works.
Standing? standingOf(SourceManifest manifest) {
  Standing? say(StandingKind kind, String otherwise) =>
      (kind: kind, note: manifest.statusNote ?? otherwise);
  return switch (manifest.status) {
    _ when !manifest.isSupported => (
      kind: StandingKind.needsApp,
      note: 'It was made for another version of Hoshi.',
    ),
    ExtensionStatus.working => null,
    ExtensionStatus.outdated => say(
      StandingKind.outdated,
      'The site has changed. Some things may not work until there is a new '
      'version.',
    ),
    ExtensionStatus.broken => say(
      StandingKind.broken,
      'Its makers say that it does not work at the moment.',
    ),
    ExtensionStatus.obsolete => say(
      StandingKind.obsolete,
      'Nobody works on it any more. Better use another one.',
    ),
  };
}

/// The standing of an installed extension, by its id. Null when all is well,
/// and while its repository has not answered.
final standingProvider = Provider.family<Standing?, String>((ref, id) {
  final extension =
      (ref.watch(installedExtensionsProvider).value ??
              const <InstalledExtension>[])
          .where((extension) => extension.id == id)
          .firstOrNull;
  if (extension == null) return null;
  final repositories = ref.watch(repositoriesProvider).value;
  final url = extension.row.repositoryUrl;
  if (repositories == null) return null;
  if (!repositories.any((repository) => repository.url == url)) {
    return (
      kind: StandingKind.outdated,
      note:
          'You removed the repository it came from, so it gets no more '
          'updates.',
    );
  }
  final index = ref.watch(repositoryIndexProvider(url)).value;
  if (index == null) return standingOf(extension.manifest);
  final listed = index.extensions
      .where((listing) => listing.manifest.id == id)
      .firstOrNull
      ?.manifest;
  if (listed == null) {
    return index.unreadable.contains(id)
        ? (
            kind: StandingKind.needsApp,
            note: 'Its new version was made for another version of Hoshi.',
          )
        : (
            kind: StandingKind.obsolete,
            note:
                'Its repository does not have it any more, so it gets no more '
                'updates.',
          );
  }
  // An update may be what puts it right, unless that does not work either.
  final update = ref.watch(allNewUpdatesProvider)[id]?.manifest;
  if (update != null && update.status == ExtensionStatus.working) {
    return (
      kind: StandingKind.needsUpdate,
      note: update.changes[update.version] ?? 'A newer version is here.',
    );
  }
  return standingOf(listed);
});

/// The label for a [Standing].
class StandingMark extends StatelessWidget {
  const StandingMark(this.standing, {super.key});

  final Standing standing;

  @override
  Widget build(BuildContext context) {
    final (back, front) = _colorsOf(standing.kind, Theme.of(context));
    return Tooltip(
      message: standing.note,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: back,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          standing.kind.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: front, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// The label with what is behind it, for the page of an extension.
class StandingCard extends StatelessWidget {
  const StandingCard(this.standing, {super.key});

  final Standing standing;

  @override
  Widget build(BuildContext context) {
    final (back, front) = _colorsOf(standing.kind, Theme.of(context));
    return Card(
      color: back,
      child: ListTile(
        textColor: front,
        iconColor: front,
        leading: Icon(
          standing.kind == StandingKind.obsolete
              ? Icons.heart_broken_rounded
              : Icons.info_outline_rounded,
        ),
        title: Text(standing.kind.label),
        subtitle: Text(standing.note),
      ),
    );
  }
}

(Color, Color) _colorsOf(StandingKind kind, ThemeData theme) {
  final colors = theme.colorScheme;
  return switch (kind) {
    StandingKind.obsolete ||
    StandingKind.broken => (colors.errorContainer, colors.onErrorContainer),
    StandingKind.needsUpdate => (
      colors.primaryContainer,
      colors.onPrimaryContainer,
    ),
    StandingKind.outdated || StandingKind.needsApp => (
      colors.tertiaryContainer,
      colors.onTertiaryContainer,
    ),
  };
}
