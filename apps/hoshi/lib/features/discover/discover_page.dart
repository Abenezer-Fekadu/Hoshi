import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/net/offline.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../downloads/offline_view.dart';
import '../media/surprise_button.dart';
import '../search/search_door.dart';
import 'explore.dart';
import 'trending_carousel.dart';

/// Shelves from the catalogue, and the way to its search.
class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key});

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  /// The card in front, which colours the page.
  CatalogMedia? _focused;

  @override
  Widget build(BuildContext context) {
    final type = ref.setting(Settings.mediaType);
    final shelves = ref.watch(shelvesProvider(type));
    final trending = shelves.value?[Shelf.trending];
    final focused = _focused?.type == type ? _focused : trending?.firstOrNull;
    return Stack(
      children: [
        PageWash(cover: focused?.cover),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              PageHeader(
                title: 'Discover',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    if (!ref.watch(offlineProvider).isOn)
                      const SurpriseButton(),
                    const MediaTypeSwitch(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
                child: SearchDoor(type),
              ),
              if (ref.watch(offlineProvider).isOn)
                const Expanded(child: OfflineView())
              else
                Expanded(
                  child: FadeSwitcher(
                    child: AsyncView(
                      key: ValueKey(type),
                      value: shelves,
                      loading: const _ShelvesSkeleton(),
                      onRetry: () => ref.invalidate(shelvesProvider(type)),
                      data: (shelves) => _shelves(type, shelves),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _shelves(MediaType type, Map<Shelf, List<CatalogMedia>> shelves) {
    final trending = shelves[Shelf.trending]!;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(shelvesProvider(type).future),
      child: CustomScrollView(
        slivers: [
          if (trending.isNotEmpty)
            SliverToBoxAdapter(
              child: Entrance(
                child: TrendingCarousel(
                  type,
                  trending,
                  onFocused: (media) => setState(() => _focused = media),
                ),
              ),
            ),
          SliverList.list(
            children: [
              for (final MapEntry(key: shelf, value: media) in shelves.entries)
                if (shelf != Shelf.trending) ShelfRow(type, shelf, media),
            ],
          ),
          const SliverToBoxAdapter(child: BottomClearance()),
        ],
      ),
    );
  }
}

class _ShelvesSkeleton extends StatelessWidget {
  const _ShelvesSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(gutter, 60, gutter, 0),
    children: const [
      Skeleton(height: 208, radius: 30),
      SizedBox(height: 60),
      Skeleton(height: 198),
    ],
  );
}
