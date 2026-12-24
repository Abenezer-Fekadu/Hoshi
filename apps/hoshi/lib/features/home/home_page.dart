import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/category_repository.dart';
import '../../core/database/database.dart';
import '../../core/library_repository.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/list_order.dart';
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
    final type = ref.setting(Settings.mediaType);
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

  /// The category to show, or null for everything.
  int? _category;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final tracker = ref.watch(mainTrackerProvider);
    final signIn = ref.watch(signInProvider(tracker.id));
    final list = ref.watch(myListProvider(type));
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final members = ref.watch(categoryMembersProvider).value ?? const {};
    // It may have been deleted in the settings.
    final category = categories.any((c) => c.id == _category)
        ? _category
        : null;
    bool shown(CategoryMember title) =>
        category == null || (members[category]?.contains(title) ?? false);
    final all = list.value ?? const <ListItem>[];
    final items = inOrder(
      ref.setting(Settings.listOrder),
      all.where((item) => shown(catalogueMember(item.media.ids.anilist))),
      ref.watch(titleOfProvider),
    );
    final lists = ref.watch(preferencesProvider).get(Settings.homeLists);
    final saved = [
      for (final title
          in ref.watch(libraryProvider(type)).value ?? const <SavedTitle>[])
        if (shown((sourceId: title.sourceId, entryId: title.entryId))) title,
    ];
    final unfinished = [
      for (final item in ref.watch(historyProvider).value ?? <HistoryItem>[])
        if (item.title.type == type && !item.progress.completed) item,
    ];
    final cover = unfinished.isNotEmpty
        ? unfinished[_focused.clamp(0, unfinished.length - 1)].title.cover
        : all.firstOrNull?.media.cover ?? saved.firstOrNull?.cover;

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
                else if (all.isEmpty)
                  SliverToBoxAdapter(child: _emptyList(context, type)),
                if (categories.isNotEmpty)
                  SliverToBoxAdapter(child: _categoryBar(categories, category)),
                if (category != null && items.isEmpty && saved.isEmpty)
                  SliverToBoxAdapter(
                    child: MessageView(
                      icon: Icons.folder_open_rounded,
                      title: 'No ${type.name} in this category',
                      message: 'Use the folder button on the page of a title.',
                    ),
                  ),
                for (final status in const [
                  ListStatus.current,
                  ListStatus.repeating,
                  ListStatus.planning,
                  ListStatus.paused,
                  ListStatus.completed,
                  ListStatus.dropped,
                ])
                  if (lists.contains(status))
                    ..._shelf(status, category == null, [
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

  Widget _categoryBar(List<Category> categories, int? chosen) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(gutter, 22, gutter, 0),
        child: Row(
          spacing: 8,
          children: [
            for (final (id, name) in [
              (null, 'All'),
              for (final category in categories) (category.id, category.name),
            ])
              ChoiceChip(
                label: Text(name),
                showCheckmark: false,
                selected: id == chosen,
                onSelected: (_) => setState(() => _category = id),
              ),
          ],
        ),
      );

  List<Widget> _shelf(ListStatus status, bool whole, List<ListItem> items) => [
    if (items.isNotEmpty) ...[
      SliverToBoxAdapter(
        child: SectionTitle(
          status.label(widget.type),
          // The page behind this knows nothing of categories.
          trailing: !whole
              ? null
              : TextButton(
                  onPressed: () =>
                      context.push(Routes.list(widget.type, status)),
                  child: Text('Show all ${items.length}'),
                ),
        ),
      ),
      SliverToBoxAdapter(
        child: TitleShelf(
          count: whole ? items.length.clamp(0, _shelfLength) : items.length,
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
