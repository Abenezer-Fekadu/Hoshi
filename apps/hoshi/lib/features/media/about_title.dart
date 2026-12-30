import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/tracking/title_extras.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/fact_list.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../people/credit_tile.dart';
import '../statistics/charts.dart';
import 'fold.dart';
import 'media_tile.dart';
import 'title_extras.dart';

void _open(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

/// Everything worth knowing about a title, as a sliver.
class AboutTitle extends StatelessWidget {
  const AboutTitle(this.details, {super.key});

  final CatalogDetails details;

  @override
  Widget build(BuildContext context) {
    final media = details.media;
    final anime = media.type == MediaType.anime;
    final others = media.titles.all;
    final length = media.minutesPerUnit;
    final streams = details.links.where((link) => link.streams).toList();
    final pages = details.links.where((link) => !link.streams).toList();
    final numbers = [
      if (media.score != null) ('${media.score}%', 'average score'),
      if (details.popularity case final count? when count > 0)
        (formatCount(count), 'have it listed'),
      if (details.favourites case final count? when count > 0)
        (formatCount(count), 'love it'),
    ];
    return SliverList.list(
      children: [
        const SizedBox(height: 22),
        if (details.description != null)
          _padded(Entrance(child: ExpandableText(details.description!))),
        if (numbers.isNotEmpty) ...[
          const SizedBox(height: 18),
          Entrance(index: 1, child: _Card(NumberRow(numbers))),
        ],
        if (details.rankings.isNotEmpty) ...[
          const SizedBox(height: 14),
          Entrance(index: 2, child: _Rankings(details.rankings)),
        ],
        const SizedBox(height: 8),
        if (details.trailer case final trailer?)
          Fold(
            'trailer',
            'Trailer',
            builder: (_) => _padded(TrailerCard(trailer)),
          ),
        if (details.related.isNotEmpty)
          Fold(
            'related',
            'Related',
            builder: (_) => TitleShelf(
              count: details.related.length,
              itemBuilder: (index) {
                final RelatedMedia(:relation, :media) = details.related[index];
                return MediaTile(media, from: 'related', caption: relation);
              },
            ),
          ),
        if (isPartOfSeries(details))
          Fold(
            'order',
            anime ? 'Watch order' : 'Reading order',
            startsOpen: false,
            builder: (_) => WatchOrder(media),
          ),
        if (media.ids.mal case final mal?) ...[
          if (anime)
            Fold(
              'songs',
              'Openings and endings',
              startsOpen: false,
              builder: (_) => ThemeSongList(mal, anime: media.titles.all.first),
            ),
          Fold(
            'news',
            'Recent news',
            startsOpen: false,
            builder: (_) => TitleNewsList(media.type, mal),
          ),
        ],
        if (details.characters.isNotEmpty)
          Fold(
            'characters',
            'Characters',
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CreditShelf(details.characters, from: 'characters'),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: gutter - 8),
                    child: TextButton(
                      onPressed: () =>
                          context.push(Routes.characters(media.ids.anilist)),
                      child: const Text('All characters'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Fold(
          'details',
          'Details',
          builder: (_) => FactList({
            'Status': media.status?.label,
            'Season': details.season,
            anime ? 'Aired' : 'Published': _between(
              details.startedOn,
              details.endedOn,
            ),
            'Based on': details.source,
            details.studios.length > 1 ? 'Studios' : 'Studio': details.studios
                .join(', '),
            'Length': switch (length) {
              null => null,
              1 => '1 minute',
              final minutes => '$minutes minutes',
            },
            'Volumes': media.volumeCount == null
                ? null
                : '${media.volumeCount}',
            'Produced by': details.producers.join(', '),
            'Hashtag': details.hashtag,
            'Also known as': others.skip(1).join('\n'),
          }),
        ),
        if (details.tags.isNotEmpty)
          Fold(
            'tags',
            'What it is about',
            builder: (_) => _padded(_Tags(details.tags)),
          ),
        if (details.scores.isNotEmpty)
          Fold(
            'scores',
            'How people scored it',
            builder: (_) => _Card(
              ScoreColumns(
                details.scores,
                noun: 'person',
                plural: 'people',
                format: formatCount,
              ),
            ),
          ),
        if (details.audience.values.any((count) => count > 0))
          Fold(
            'audience',
            'Where it is on their lists',
            builder: (_) => _Card(
              BarList([
                for (final status in ListStatus.values)
                  if (details.audience[status] case final count?)
                    (status.label(media.type), count),
              ], format: formatCount),
            ),
          ),
        if (details.staff.isNotEmpty)
          Fold(
            'staff',
            'Made by',
            builder: (_) => CreditShelf(details.staff, from: 'staff'),
          ),
        if (details.reviews.isNotEmpty)
          Fold('reviews', 'Reviews', builder: (_) => _Reviews(details.reviews)),
        if (streams.isNotEmpty)
          Fold(
            'streams',
            anime ? 'Where to watch' : 'Where to read',
            builder: (_) => _padded(_Links(streams)),
          ),
        if (pages.isNotEmpty)
          Fold(
            'links',
            'Official links',
            builder: (_) => _padded(_Links(pages)),
          ),
        if (details.recommended.isNotEmpty)
          Fold(
            'recommended',
            'You might also like',
            builder: (_) => TitleShelf(
              count: details.recommended.length,
              itemBuilder: (index) =>
                  MediaTile(details.recommended[index], from: 'recommended'),
            ),
          ),
      ],
    );
  }

  static String? _between(PartialDate? start, PartialDate? end) {
    if (start == null) return null;
    return end == null || '$end' == '$start' ? '$start' : '$start\nto $end';
  }

  static Widget _padded(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: gutter),
    child: child,
  );
}

class _Card extends StatelessWidget {
  const _Card(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => AboutTitle._padded(
    Card(
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    ),
  );
}

class _Rankings extends StatelessWidget {
  const _Rankings(this.rankings);

  final List<String> rankings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Row(
        spacing: 8,
        children: [
          for (final ranking in rankings)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: colors.secondaryContainer,
              ),
              child: Row(
                spacing: 6,
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                  Text(ranking, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The picture of a trailer. Plays it where it is.
class TrailerCard extends StatelessWidget {
  const TrailerCard(this.trailer, {super.key});

  final Trailer trailer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Pressable(
          label: 'Watch the trailer on ${trailer.site}',
          onTap: () => _open(trailer.url),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(cornerRadius),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: colors.surfaceContainerHighest),
                  if (trailer.picture != null)
                    Image(
                      image: remoteImageProvider(trailer.picture!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.center,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x000B0D12), Color(0xD90B0D12)],
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 38,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 14,
                    child: Text(
                      'Watch on ${trailer.site}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Themes, with how well each one fits. Those that give something away stay
/// hidden until they are asked for.
class _Tags extends StatefulWidget {
  const _Tags(this.tags);

  final List<MediaTag> tags;

  @override
  State<_Tags> createState() => _TagsState();
}

class _TagsState extends State<_Tags> {
  static const _few = 10;

  var _all = false;
  var _spoilers = false;

  @override
  Widget build(BuildContext context) {
    final safe = widget.tags.where((tag) => !tag.isSpoiler).toList();
    final spoilers = widget.tags.where((tag) => tag.isSpoiler).toList();
    final colors = Theme.of(context).colorScheme;
    return AnimatedSize(
      duration: Motion.of(context, Motion.standard),
      curve: Motion.settle,
      alignment: Alignment.topCenter,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tag in [
            ..._all ? safe : safe.take(_few),
            if (_spoilers) ...spoilers,
          ])
            Tooltip(
              message: tag.description ?? tag.name,
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 4),
              child: Chip(
                label: Text.rich(
                  TextSpan(
                    text: tag.name,
                    children: [
                      TextSpan(
                        text: '  ${tag.match}%',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!_all && safe.length > _few)
            ActionChip(
              label: Text('${safe.length - _few} more'),
              onPressed: () => setState(() => _all = true),
            ),
          if (!_spoilers && spoilers.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.visibility_off_rounded, size: 16),
              label: Text(
                spoilers.length == 1
                    ? 'Show 1 spoiler'
                    : 'Show ${spoilers.length} spoilers',
              ),
              onPressed: () => setState(() => _spoilers = true),
            ),
        ],
      ),
    );
  }
}

class _Reviews extends StatelessWidget {
  const _Reviews(this.reviews);

  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      height: 60 + MediaQuery.textScalerOf(context).scale(112),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        clipBehavior: Clip.none,
        itemCount: reviews.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final (:author, :summary, :score, :url) = reviews[index];
          final card = Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (score != null)
                        Text('$score%', style: theme.textTheme.titleMedium),
                    ],
                  ),
                ],
              ),
            ),
          );
          return SizedBox(
            width: 280,
            child: url == null
                ? card
                : Pressable(onTap: () => _open(url), child: card),
          );
        },
      ),
    );
  }
}

class _Links extends StatelessWidget {
  const _Links(this.links);

  final List<OfficialLink> links;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (:name, :url, streams: _) in links)
        ActionChip(
          avatar: const Icon(Icons.open_in_new_rounded, size: 16),
          label: Text(name),
          tooltip: url.host,
          onPressed: () {
            Haptics.choose();
            _open(url);
          },
        ),
    ],
  );
}
