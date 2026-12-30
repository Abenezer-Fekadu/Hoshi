import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/card_style.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import '../../core/tracking/title_extras.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';
import 'fold.dart';
import 'media_tile.dart';

/// A card in the place of what could not be had.
class _Failed extends StatelessWidget {
  const _Failed({
    required this.title,
    required this.error,
    required this.onRetry,
    required this.elsewhere,
  });

  final String title;
  final Object error;
  final VoidCallback onRetry;

  /// Another place to look.
  final ({String label, Uri url}) elsewhere;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: context.corner(14),
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                size: 22,
                color: colors.primary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(
                    errorMessage(error),
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: () => launchUrl(
                          elsewhere.url,
                          mode: LaunchMode.externalApplication,
                        ),
                        child: Text(elsewhere.label),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// All parts of a story in the order they came out, with the one that is open
/// marked.
class WatchOrder extends ConsumerWidget {
  const WatchOrder(this.media, {super.key});

  final CatalogMedia media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = media.ids.anilist;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 6),
      child: switch (ref.watch(seriesProvider(id))) {
        AsyncValue(value: final parts?) => _list(parts, id),
        AsyncValue(:final error?, isLoading: false) => _Failed(
          title: 'The order could not be loaded',
          error: error,
          onRetry: () => ref.invalidate(seriesProvider(id)),
          elsewhere: (
            label: 'Open AniList',
            url: Uri.https('anilist.co', '/${media.type.name}/$id'),
          ),
        ),
        _ => const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ),
        ),
      },
    );
  }

  Widget _list(List<SeriesPart> parts, int id) {
    var number = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, part) in parts.indexed)
          _Part(
            part,
            number: part.isMain ? ++number : null,
            isHere: part.media.ids.anilist == id,
            isFirst: index == 0,
            isLast: index == parts.length - 1,
          ),
      ],
    );
  }
}

class _Part extends ConsumerWidget {
  const _Part(
    this.part, {
    required this.number,
    required this.isHere,
    required this.isFirst,
    required this.isLast,
  });

  final SeriesPart part;

  /// Null for what happens beside the story.
  final int? number;
  final bool isHere;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final SeriesPart(:media, :startsOn) = part;
    final flight = flightOf(ref, media, 'order');
    final status = ref
        .watch(listEntryProvider((type: media.type, id: media.ids.anilist)))
        ?.status;
    final count = media.unitCount;
    final unit = media.type == MediaType.anime ? 'episode' : 'chapter';
    Widget line(bool shown) => Expanded(
      child: Container(
        width: 2,
        color: shown ? colors.outlineVariant : Colors.transparent,
      ),
    );
    return IntrinsicHeight(
      child: Row(
        spacing: 12,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                line(!isFirst),
                Container(
                  width: number == null ? 12 : 28,
                  height: number == null ? 12 : 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isHere
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                  ),
                  child: number == null
                      ? null
                      : Text(
                          '$number',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isHere
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                ),
                line(!isLast),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Pressable(
                onTap: () {
                  if (isHere) return;
                  context.push(
                    Routes.media(media.type, media.ids.anilist),
                    extra: flight,
                  );
                },
                child: Card(
                  // In the shape of every other card.
                  shape: isHere
                      ? (theme.cardTheme.shape as OutlinedBorder?)?.copyWith(
                          side: BorderSide(color: colors.primary, width: 1.5),
                        )
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      spacing: 14,
                      children: [
                        SizedBox(
                          width: 48,
                          child: CoverImage(
                            cover: media.cover,
                            title: '',
                            radius: 10,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Text(
                                flight.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                [
                                  if (number == null) 'Side story',
                                  ?media.format,
                                  if (startsOn != null)
                                    '$startsOn'
                                  else
                                    'No date yet',
                                  if (count != null)
                                    '$count $unit${count == 1 ? '' : 's'}',
                                ].join(' · '),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              if (isHere || status != null)
                                Text(
                                  [
                                    if (isHere) 'You are here',
                                    ?status?.label(media.type),
                                  ].join(' · '),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The songs of a title and the news about it. Each is only there when there
/// is something in it, so nothing is while that is not known.
class SongsAndNews extends ConsumerWidget {
  const SongsAndNews(this.title, this.name, {super.key});

  final MalTitle title;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(malTitleProvider(title)).value;
    return AnimatedSize(
      duration: Motion.of(context, Motion.standard),
      curve: Motion.settle,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page != null &&
              (page.songs.openings.isNotEmpty || page.songs.endings.isNotEmpty))
            Fold(
              'songs',
              page.songs.endings.isEmpty
                  ? 'Openings'
                  : page.songs.openings.isEmpty
                  ? 'Endings'
                  : 'Openings and endings',
              startsOpen: false,
              builder: (_) => _SongList(page.songs, anime: name),
            ),
          if (page != null && page.news.isNotEmpty)
            Fold(
              'news',
              'Recent news',
              startsOpen: false,
              builder: (_) => _NewsList(title, first: page.news),
            ),
        ],
      ),
    );
  }
}

class _SongList extends StatelessWidget {
  const _SongList(this.songs, {required this.anime});

  final ThemeSongs songs;
  final String anime;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: Theme.of(context).colorScheme.primary);
    final ThemeSongs(:openings, :endings) = songs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (name, list) in [
            ('Openings', openings),
            ('Endings', endings),
          ])
            if (list.isNotEmpty) ...[
              // Otherwise the name of the whole part says it.
              if (openings.isNotEmpty && endings.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                  child: Text(name, style: style),
                ),
              Card(
                child: Column(
                  children: [
                    for (final (index, song) in list.indexed)
                      _Song(index + 1, song, anime: anime),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

Uri _search(String words) =>
    Uri.https('www.youtube.com', 'results', {'search_query': words});

class _Song extends StatelessWidget {
  const _Song(this.number, this.song, {required this.anime});

  final int number;
  final ThemeSong song;
  final String anime;

  @override
  Widget build(BuildContext context) {
    final about = [
      ?song.artist,
      if (song.episodes case final episodes?)
        RegExp(r'^\d+$').hasMatch(episodes)
            ? 'Episode $episodes'
            : 'Episodes $episodes',
    ].join(' · ');
    return ListTile(
      leading: Text('$number', style: Theme.of(context).textTheme.titleMedium),
      minLeadingWidth: 20,
      title: Text(song.name),
      subtitle: about.isEmpty ? null : Text(about),
      trailing: const Icon(Icons.play_circle_outline_rounded),
      onTap: () => launchUrl(
        song.link ?? _search([anime, song.name, ?song.artist].join(' ')),
        mode: LaunchMode.externalApplication,
      ),
    );
  }
}

class _NewsList extends ConsumerWidget {
  const _NewsList(this.title, {required this.first});

  final MalTitle title;

  /// Shown until all are there.
  final List<TitleNews> first;

  /// Older news are hardly news.
  static const _most = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final news = ref.watch(titleNewsProvider(title)).value ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in (news.isEmpty ? first : news).take(_most))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Pressable(
                onTap: () =>
                    launchUrl(item.link, mode: LaunchMode.externalApplication),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 14,
                      children: [
                        if (item.picture != null)
                          SizedBox(
                            width: 60,
                            child: CoverImage(
                              cover: item.picture,
                              title: '',
                              radius: 12,
                            ),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Text(
                                item.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                              if (item.at case final at?)
                                Text(formatDay(context, at), style: muted),
                              if (item.text.isNotEmpty)
                                Text(
                                  item.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: muted,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The ways to what came before and what comes next, at the top of a title.
class SeasonButtons extends ConsumerWidget {
  const SeasonButtons(this.details, {super.key});

  final CatalogDetails details;

  static List<RelatedMedia> of(CatalogDetails details) => [
    for (final kind in const ['Prequel', 'Sequel'])
      ?details.related
          .where(
            (related) =>
                related.relation == kind &&
                related.media.type == details.media.type,
          )
          .firstOrNull,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    spacing: 10,
    children: [
      for (final RelatedMedia(:relation, :media) in of(details))
        Expanded(
          child: _Season(
            relation,
            media,
            title: ref.watch(titleOfProvider)(media),
          ),
        ),
    ],
  );
}

class _Season extends ConsumerWidget {
  const _Season(this.relation, this.media, {required this.title});

  final String relation;
  final CatalogMedia media;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    const light = Colors.white;
    final before = relation == 'Prequel';
    final arrow = Icon(
      before ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
      color: light,
    );
    final picture = media.banner ?? media.cover;
    return Pressable(
      label: '$relation: $title',
      onTap: () => context.push(
        Routes.media(media.type, media.ids.anilist),
        extra: flightOf(ref, media, relation),
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: theme.colorScheme.primaryContainer),
            ),
            if (picture != null)
              Positioned.fill(
                child: Image(
                  image: remoteImageProvider(picture),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
            const Positioned.fill(child: ColoredBox(color: Color(0x9E0B0D12))),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Row(
                children: [
                  if (before) arrow,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: before
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        Text(
                          relation,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: light.withValues(alpha: .8),
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: light,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!before) arrow,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
