import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart' show DownloadState;
import '../../core/downloads/downloads.dart';
import '../../core/home_sections.dart';
import '../../core/library_repository.dart';
import '../../core/local/local_source.dart' show localSourceId;
import '../../core/net/offline.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/device_list.dart';
import '../../core/tracking/my_list.dart';
import '../../core/tracking/stories.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../accounts/account_avatar.dart';
import '../accounts/sign_in_sheet.dart';
import '../calendar/calendar_page.dart';
import '../downloads/offline_view.dart';
import '../lists/section_tabs.dart';
import '../lists/section_titles.dart';
import '../news/new_units_page.dart';
import '../profile/story_row.dart';
import 'arrange_sheet.dart';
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

  /// The list in front when lists are shown as tabs.
  HomeSection? _tab;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final wide = isWide(context);
    final tracker = ref.watch(mainTrackerProvider);
    final signIn = ref.watch(signInProvider(tracker.id));
    final onDevice = tracker is DeviceList;
    final list = ref.watch(myListProvider(type));
    final all = list.value ?? const <ListItem>[];
    final parts = [
      for (final (:section, :shown) in ref.watch(homePartsProvider))
        if (shown) section,
    ];
    final offline = ref.watch(offlineProvider).isOn;
    final kept = [
      if (offline)
        for (final item
            in ref.watch(downloadsProvider).value ?? const <DownloadItem>[])
          if (item.row.state == DownloadState.done) item,
    ];
    final unfinished = [
      if (parts.contains(HomeSection.unfinished))
        for (final item in ref.watch(historyProvider).value ?? <HistoryItem>[])
          if (item.title.type == type &&
              !item.progress.completed &&
              (!offline ||
                  item.title.sourceId == localSourceId ||
                  kept.any(
                    (d) =>
                        d.row.sourceId == item.title.sourceId &&
                        d.row.unitId == item.progress.unitId,
                  )))
            item,
    ];
    final keptTitles = {
      for (final item in kept)
        if (item.title.type == type) item.title.key: item.title,
    }.values.toList();
    final sections = [
      for (final section in parts)
        if (section != HomeSection.unfinished)
          if (titlesOf(ref, section, type, from: 'home') case final titles
              when titles.count > 0)
            (section, titles),
    ];
    final cover = unfinished.isNotEmpty
        ? unfinished[_focused.clamp(0, unfinished.length - 1)].title.cover
        : all.firstOrNull?.media.cover ??
              ref.watch(libraryProvider(type)).value?.firstOrNull?.cover;
    final carousel = SliverToBoxAdapter(
      child: unfinished.isEmpty
          ? null
          : Entrance(
              child: ContinueCarousel(
                unfinished,
                onFocused: (index) => setState(() => _focused = index),
              ),
            ),
    );
    // Before anything else, unless the person moved lists above it.
    final carouselAt = ref.setting(Settings.homeLayout) == HomeLayout.tabs
        ? 0
        : sections
              .takeWhile(
                (s) =>
                    parts.indexOf(s.$1) < parts.indexOf(HomeSection.unfinished),
              )
              .length;

    final arrange = FloatingIconButton(
      icon: Icons.dashboard_customize_rounded,
      label: 'Change Home',
      onTap: () => showArrangeHome(context),
    );

    return Stack(
      children: [
        PageWash(cover: cover),
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => (ref..invalidate(storiesProvider))
                .refresh(myListProvider(type).future)
                .then<void>((_) {}, onError: (_) {}),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: PageHeader(
                    title: 'Home',
                    leading: onDevice || signIn.value == null
                        ? null
                        : Pressable(
                            label: 'Your profile',
                            onTap: () => context.push(Routes.profile),
                            child: AccountAvatar(signIn.value!.account),
                          ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 10,
                      children: [
                        if (wide) const MediaTypeSwitch(),
                        FloatingIconButton(
                          icon: Icons.search_rounded,
                          label: 'Search',
                          onTap: () => context.push(Routes.search()),
                        ),
                        const CalendarButton(),
                        const UpdatesButton(),
                        if (wide) arrange,
                      ],
                    ),
                  ),
                ),
                if (!wide)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [const MediaTypeSwitch(), arrange],
                      ),
                    ),
                  ),
                if (!offline &&
                    ref.setting(Settings.showStories) &&
                    ref.watch(reelsProvider).isNotEmpty)
                  const SliverPadding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    sliver: SliverToBoxAdapter(child: StoryRow()),
                  ),
                if (carouselAt == 0) carousel,
                if (offline) ...[
                  const SliverToBoxAdapter(
                    child: SectionTitle('On this device'),
                  ),
                  SliverToBoxAdapter(
                    child: keptTitles.isEmpty
                        ? OfflineView(type: type)
                        : TitleShelf(
                            count: keptTitles.length,
                            itemBuilder: (index) =>
                                SavedTile(keptTitles[index], from: 'kept'),
                          ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton(
                            onPressed: () => context.push(Routes.downloads),
                            child: const Text('All downloads'),
                          ),
                          if (type == MediaType.manga)
                            OutlinedButton(
                              onPressed: () => context.push(Routes.files),
                              child: const Text('Local sources'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ] else if (list.hasError && !list.isLoading)
                  SliverToBoxAdapter(
                    child: MessageView.error(
                      list.error!,
                      onRetry: () => ref.invalidate(myListProvider(type)),
                    ),
                  )
                else if (!list.hasValue)
                  const SliverToBoxAdapter(child: _ListSkeleton())
                else if (all.isEmpty)
                  SliverToBoxAdapter(
                    child: onDevice
                        ? _Welcome(type)
                        : _emptyList(context, type),
                  ),
                const SliverToBoxAdapter(child: _Filters()),
                if (ref.setting(Settings.homeLayout) == HomeLayout.tabs)
                  ..._tabs(sections)
                else
                  for (final (index, (section, titles))
                      in sections.indexed) ...[
                    ..._shelf(section, titles),
                    if (index + 1 == carouselAt) carousel,
                  ],
                const SliverToBoxAdapter(child: BottomClearance()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _shelf(HomeSection section, SectionTitles titles) => [
    SliverToBoxAdapter(
      child: SectionTitle(
        section.label(widget.type),
        trailing: TextButton(
          onPressed: () => context.push(Routes.list(widget.type, section)),
          child: Text(
            ref.setting(Settings.homeCounts)
                ? 'Show all ${titles.count}'
                : 'Show all',
          ),
        ),
      ),
    ),
    SliverToBoxAdapter(
      child: TitleShelf(
        count: titles.count.clamp(0, _shelfLength),
        itemBuilder: titles.tile,
      ),
    ),
  ];

  List<Widget> _tabs(List<(HomeSection, SectionTitles)> sections) {
    if (sections.isEmpty) return const [];
    final (open, titles) = sections.firstWhere(
      (section) => section.$1 == _tab,
      orElse: () => sections.first,
    );
    return [
      SliverToBoxAdapter(
        child: SectionTabs(
          [
            for (final (section, titles) in sections)
              (section: section, count: titles.count),
          ],
          type: widget.type,
          open: open,
          counts: ref.setting(Settings.homeCounts),
          onChanged: (section) => setState(() => _tab = section),
        ),
      ),
      TitleGrid(
        // Anew for each tab, so that its posters make their entrance.
        key: ValueKey(open.id),
        count: titles.count,
        itemBuilder: titles.tile,
      ),
    ];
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

/// Says that the lists leave something out, or one would look for it in vain.
class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = [
      for (final (toggle, label) in homeFilters)
        if (ref.setting(toggle)) (toggle, label),
    ];
    if (on.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (toggle, label) in on)
            InputChip(
              avatar: const Icon(Icons.filter_list_rounded, size: 18),
              label: Text(label),
              onPressed: () => showArrangeHome(context, tab: HomeTab.titles),
              deleteIcon: const Icon(Icons.close_rounded, size: 18),
              deleteButtonTooltipMessage: 'Show everything',
              onDeleted: () => ref.change(toggle, false).ignore(),
            ),
        ],
      ),
    );
  }
}

/// For somebody without an account who has nothing on their list yet.
class _Welcome extends ConsumerWidget {
  const _Welcome(this.type);

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracker = ref.watch(offeredTrackerProvider);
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
                  'Your ${type.name} list starts here',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Find something you like and add it. Hoshi keeps your list on '
                  'this device, and you need no account.',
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
                      onPressed: () => context.go(Routes.discover),
                      child: Text('Discover ${type.name}'),
                    ),
                    OutlinedButton(
                      onPressed: () => showSignIn(context, tracker),
                      child: Text('Connect ${tracker.name}'),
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
