import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/my_list.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../accounts/account_avatar.dart';
import '../accounts/sign_in_sheet.dart';
import '../media/media_tile.dart';
import 'continue_carousel.dart';

/// What the person is in the middle of, and their lists.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(preferencesProvider.select((p) => p.mediaType));
    return FadeSwitcher(child: _Home(type, key: ValueKey(type)));
  }
}

class _Home extends ConsumerStatefulWidget {
  const _Home(this.type, {super.key});

  final MediaType type;

  @override
  ConsumerState<_Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<_Home> {
  static const _shelfLength = 20;

  /// Which of the unfinished titles is in front. Its cover colours the page.
  var _focused = 0;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final tracker = ref.watch(mainTrackerProvider);
    final signIn = ref.watch(signInProvider(tracker.id));
    final list = ref.watch(myListProvider(type));
    final items = list.value ?? const <ListItem>[];
    final saved =
        ref.watch(libraryProvider(type)).value ?? const <SavedTitle>[];
    final unfinished = [
      for (final item in ref.watch(historyProvider).value ?? <HistoryItem>[])
        if (item.title.type == type && !item.progress.completed) item,
    ];
    final cover = unfinished.isNotEmpty
        ? unfinished[_focused.clamp(0, unfinished.length - 1)].title.cover
        : items.firstOrNull?.media.cover ?? saved.firstOrNull?.cover;

    return Stack(
      children: [
        PageWash(cover: cover),
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => ref
                .refresh(myListProvider(type).future)
                .then<void>((_) {}, onError: (_) {}),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: PageHeader(
                    title: 'Home',
                    leading: signIn.value == null
                        ? null
                        : Pressable(
                            label: 'Your account',
                            onTap: () => context.go(Routes.settings),
                            child: AccountAvatar(signIn.value!.account),
                          ),
                    trailing: const MediaTypeSwitch(),
                  ),
                ),
                if (unfinished.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Entrance(
                      child: ContinueCarousel(
                        unfinished,
                        onFocused: (index) => setState(() => _focused = index),
                      ),
                    ),
                  ),
                if (signIn.hasValue && signIn.value == null)
                  SliverToBoxAdapter(child: _ConnectCard(tracker))
                else if (list.hasError && !list.isLoading)
                  SliverToBoxAdapter(
                    child: MessageView.error(
                      list.error!,
                      onRetry: () => ref.invalidate(myListProvider(type)),
                    ),
                  )
                else if (!list.hasValue)
                  const SliverToBoxAdapter(child: _ListSkeleton())
                else if (items.isEmpty)
                  SliverToBoxAdapter(child: _emptyList(context, type)),
                for (final status in const [
                  ListStatus.current,
                  ListStatus.repeating,
                  ListStatus.planning,
                  ListStatus.paused,
                  ListStatus.completed,
                  ListStatus.dropped,
                ])
                  ..._shelf(status, [
                    for (final item in items)
                      if (item.entry.status == status) item,
                  ]),
                if (saved.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: SectionTitle('Saved on this device'),
                  ),
                  SliverToBoxAdapter(
                    child: TitleShelf(
                      count: saved.length,
                      itemBuilder: (index) => _savedTile(saved[index]),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: BottomClearance()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _shelf(ListStatus status, List<ListItem> items) => [
    if (items.isNotEmpty) ...[
      SliverToBoxAdapter(
        child: SectionTitle(
          status.label(widget.type),
          trailing: TextButton(
            onPressed: () => context.push(Routes.list(widget.type, status)),
            child: Text('Show all ${items.length}'),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: TitleShelf(
          count: items.length.clamp(0, _shelfLength),
          itemBuilder: (index) => ListItemTile(items[index], from: 'home'),
        ),
      ),
    ],
  ];

  Widget _savedTile(SavedTitle title) {
    final flight = CoverFlight(
      from: 'saved',
      id: title.key,
      title: title.name,
      cover: title.cover,
    );
    return TitleTile(
      flight: flight,
      onTap: () => context.push(Routes.title(title.key), extra: flight),
    );
  }

  Widget _emptyList(BuildContext context, MediaType type) => MessageView(
    icon: Icons.collections_bookmark_rounded,
    title: 'Your ${type.name} list is empty',
    message: 'Find something you like and add it.',
    action: FilledButton(
      onPressed: () => context.go(Routes.discover),
      child: Text('Discover ${type.name}'),
    ),
  );
}

/// Invites somebody without an account, who can also carry on without.
class _ConnectCard extends StatelessWidget {
  const _ConnectCard(this.tracker);

  final Tracker tracker;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
      child: Entrance(
        index: 1,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bring your ${tracker.name} list',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'See your lists here, and have them updated as you watch '
                  'and read.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton(
                      onPressed: () => showSignIn(context, tracker),
                      child: Text('Connect ${tracker.name}'),
                    ),
                    OutlinedButton(
                      onPressed: () => context.go(Routes.discover),
                      child: const Text('Look around first'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(gutter, 60, gutter, 0),
    child: Row(
      spacing: 14,
      children: [
        Expanded(child: Skeleton(height: 198)),
        Expanded(child: Skeleton(height: 198)),
        Expanded(child: Skeleton(height: 198)),
      ],
    ),
  );
}
