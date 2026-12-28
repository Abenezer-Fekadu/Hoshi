import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../core/library_repository.dart';
import '../../core/widgets/card_carousel.dart';
import '../../core/widgets/page_header.dart';
import '../history/history_page.dart' show progressLabel;

/// Whatever is unfinished on this device, to pick it up with one tap.
class ContinueCarousel extends StatelessWidget {
  const ContinueCarousel(this.items, {super.key, required this.onFocused});

  final List<HistoryItem> items;
  final ValueChanged<int> onFocused;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        items.first.title.type == MediaType.manga
            ? 'Continue reading'
            : 'Continue watching',
        trailing: TextButton(
          onPressed: () => context.go(Routes.history),
          child: const Text('History'),
        ),
      ),
      CardCarousel(
        count: items.length,
        onFocused: onFocused,
        itemBuilder: (index, drift) => _card(context, items[index], drift),
      ),
    ],
  );

  Widget _card(BuildContext context, HistoryItem item, double drift) {
    final HistoryItem(:title, :progress) = item;
    final colors = Theme.of(context).colorScheme;
    final anime = title.type == MediaType.anime;
    final place = progressLabel(title.type, progress);
    return FeatureCard(
      title: title.name,
      subtitle: progress.unitTitle,
      cover: title.cover,
      drift: drift,
      onTap: () => context.push(Routes.unit(title.key, progress.unitId)),
      label: 'Continue ${title.name}, ${progress.unitTitle}, $place',
      footer: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              anime ? Icons.play_arrow_rounded : Icons.menu_book_rounded,
              color: colors.onPrimary,
              size: anime ? 30 : 23,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: FeatureCard.mutedText),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: progress.total == 0
                      ? 0
                      : progress.position / progress.total,
                  minHeight: 5,
                  color: colors.primary,
                  backgroundColor: FeatureCard.text.withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
