import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/card_style.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/sources/extension_service.dart';
import '../../core/tracking/source_match.dart';
import '../../core/widgets/motion.dart';
import 'extension_widgets.dart';

/// The way to the titles inside the extensions for [type]: in all of them at
/// once, or in one of them.
class FindTitles extends ConsumerWidget {
  const FindTitles(this.type, {super.key});

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(sourcesForProvider(type)).value ?? const [];
    if (sources.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final corners = context.corner(28);
    final front = colors.onPrimaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 0),
      child: ClipRRect(
        borderRadius: corners,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            gradient: RadialGradient(
              center: const Alignment(.9, -1),
              radius: 1.3,
              colors: [
                Color.alphaBlend(
                  colors.primary.withValues(alpha: .45),
                  colors.primaryContainer,
                ),
                colors.primaryContainer,
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -22,
                top: -26,
                child: ExcludeSemantics(
                  child: Icon(
                    type == MediaType.anime
                        ? Icons.play_circle_rounded
                        : Icons.auto_stories_rounded,
                    size: 140,
                    color: front.withValues(alpha: .08),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(
                        type == MediaType.anime
                            ? 'What do you want to watch?'
                            : 'What do you want to read?',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: front,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      child: _SearchAll(type, sources),
                    ),
                    if (sources.length > 1) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                        child: Text(
                          'Or look in one of them',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: front.withValues(alpha: .8),
                          ),
                        ),
                      ),
                      _Sources(sources),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Looks like the search that it opens.
class _SearchAll extends StatelessWidget {
  const _SearchAll(this.type, this.sources);

  final MediaType type;
  final List<InstalledExtension> sources;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = sources.length == 1
        ? 'Find ${type.name} in ${sources.single.manifest.name}'
        : 'Find ${type.name} in all ${sources.length}';
    return Pressable(
      onTap: () => context.push(Routes.findInside()),
      label: text,
      radius: 26,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: context.corner(26),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: context.corner(20),
              ),
              child: Icon(
                Icons.search_rounded,
                size: 22,
                color: colors.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources(this.sources);

  final List<InstalledExtension> sources;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: Theme.of(context).colorScheme.onPrimaryContainer,
      height: 1.3,
    );
    return SizedBox(
      height: 62 + MediaQuery.textScalerOf(context).scale(18),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemExtent: 82,
        itemCount: sources.length,
        itemBuilder: (context, index) {
          final manifest = sources[index].manifest;
          return Pressable(
            key: ValueKey(manifest.id),
            onTap: () => context.push(Routes.findIn(manifest.id)),
            label: 'Look in ${manifest.name}',
            radius: 16,
            child: ExcludeSemantics(
              child: Column(
                children: [
                  ExtensionBadge(manifest, size: 54, marked: false),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      manifest.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: style,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Offers the words that were typed to find an extension for a title instead.
class FindWords extends StatelessWidget {
  const FindWords(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(gutter, 2, gutter, 0),
      color: colors.primaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        textColor: colors.onPrimaryContainer,
        iconColor: colors.onPrimaryContainer,
        leading: const Icon(Icons.travel_explore_rounded, size: 26),
        title: Text(
          'Find the title “$words”',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        subtitle: const Text('Inside all your extensions'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(Routes.findInside(words)),
      ),
    );
  }
}
