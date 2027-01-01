import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../core/widgets/card_carousel.dart';
import '../../core/widgets/page_header.dart';
import '../media/media_tile.dart';

/// What everybody is watching or reading, on large cards.
class TrendingCarousel extends StatelessWidget {
  const TrendingCarousel(this.type, this.media, {super.key, this.onFocused});

  static const _most = 8;

  final MediaType type;
  final List<CatalogMedia> media;
  final ValueChanged<CatalogMedia>? onFocused;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        Shelf.trending.label(type),
        trailing: TextButton(
          onPressed: () => context.push(Routes.shelf(type, Shelf.trending)),
          child: const Text('Show all'),
        ),
      ),
      CardCarousel(
        count: media.length.clamp(0, _most),
        onFocused: (index) => onFocused?.call(media[index]),
        itemBuilder: (index, drift) => _TrendingCard(media[index], drift),
      ),
    ],
  );
}

class _TrendingCard extends ConsumerWidget {
  const _TrendingCard(this.media, this.drift);

  final CatalogMedia media;
  final double drift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flight = flightOf(ref, media, 'trending');
    final genres = media.genres.take(2).join(', ');
    return FeatureCard(
      title: flight.title,
      subtitle: [?media.format, ?media.year].join(', '),
      cover: media.cover,
      banner: media.banner,
      heroTag: flight.tag,
      drift: drift,
      label: flight.title,
      onTap: () => context.push(
        Routes.media(media.type, media.ids.anilist),
        extra: flight,
      ),
      footer: Row(
        children: [
          if (media.score != null) ...[
            const Icon(Icons.favorite_rounded, size: 18, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              '${media.score}%',
              style: const TextStyle(
                color: FeatureCard.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              genres,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: FeatureCard.mutedText),
            ),
          ),
        ],
      ),
    );
  }
}
