import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/stories.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../accounts/account_avatar.dart';
import '../accounts/sign_in_sheet.dart';
import '../media/media_tile.dart';
import '../settings/settings_topic.dart';
import 'story_row.dart';
import 'story_viewer.dart';

/// Somebody at AniList, or the person themselves, also at MyAnimeList.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key, this.id});

  /// Null for the person who is signed in.
  final int? id;

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  String? _trackerId;

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(connectedTrackersProvider);
    final mine = widget.id == null;
    final main = ref.watch(mainTrackerProvider);
    final offered = ref.watch(offeredTrackerProvider);
    final community = ref.watch(communityProvider)?.tracker;
    final tracker = !mine
        ? community
        : connected.where((t) => t.id == _trackerId).firstOrNull ??
              connected.where((t) => t.id == main.id).firstOrNull;
    if (tracker == null) {
      return Scaffold(
        body: PageColumn(
          child: Column(
            children: [
              const PageHeader(title: 'Your profile', back: true),
              Expanded(
                child: MessageView(
                  icon: Icons.person_rounded,
                  title: 'Nobody is signed in',
                  message:
                      'Connect ${offered.name} to see your profile, and what the '
                      'people you follow are watching.',
                  action: FilledButton(
                    onPressed: () => showSignIn(context, offered),
                    child: Text('Connect ${offered.name}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final key = (trackerId: tracker.id, id: widget.id);
    final value = ref.watch(profileProvider(key));
    return Scaffold(
      body: Stack(
        children: [
          PageWash(
            cover:
                value.value?.banner ??
                value.value?.favouriteAnime.firstOrNull?.cover,
          ),
          PageColumn(
            child: Column(
              children: [
                PageHeader(
                  title: mine
                      ? 'Your profile'
                      : value.value?.account.name ?? 'Profile',
                  back: true,
                  trailing: value.value?.link == null
                      ? null
                      : FloatingIconButton(
                          icon: Icons.open_in_new_rounded,
                          label: 'Open at ${tracker.name}',
                          onTap: () => launchUrl(
                            value.value!.link!,
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                ),
                if (mine && connected.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PillSwitch(
                      options: {for (final t in connected) t.id: t.name},
                      optionWidth: 120,
                      value: tracker.id,
                      onChanged: (id) => setState(() => _trackerId = id),
                    ),
                  ),
                Expanded(
                  child: AsyncView(
                    value: value,
                    onRetry: () => ref.invalidate(profileProvider(key)),
                    data: (profile) => RefreshIndicator(
                      onRefresh: () {
                        ref
                          ..invalidate(storiesProvider)
                          ..invalidate(latelyProvider(key));
                        return ref
                            .refresh(profileProvider(key).future)
                            .then<void>((_) {}, onError: (_) {});
                      },
                      child: _Profile(profile, tracker, key),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile(this.profile, this.tracker, this.profileKey);

  final Profile profile;
  final Tracker tracker;
  final ProfileKey profileKey;

  bool get _mine => profileKey.id == null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final social = tracker is Community;
    final lately = ref.watch(latelyProvider(profileKey)).value ?? const [];
    final since = profile.since;
    Widget padded(Widget child, [double top = 0]) => Padding(
      padding: EdgeInsets.fromLTRB(gutter, top, gutter, 0),
      child: child,
    );
    return ListView(
      padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
      children: [
        if (profile.banner case final banner?)
          padded(
            ClipRRect(
              borderRadius: BorderRadius.circular(cornerRadius),
              child: AspectRatio(
                aspectRatio: 3.4,
                child: Image(
                  image: remoteImageProvider(banner),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
            ),
          ),
        padded(
          Row(
            spacing: 16,
            children: [
              _withRing(context, ref, lately),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.account.name,
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(
                      [
                        since == null
                            ? 'At ${tracker.name}'
                            : 'At ${tracker.name} since ${since.year}',
                        if (profile.followsBack) 'follows you',
                      ].join(', '),
                      style: TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
              if (!_mine && social)
                _FollowButton(
                  tracker as Community,
                  tracker.id,
                  profile,
                  key: ValueKey(profile.isFollowed),
                ),
            ],
          ),
          14,
        ),
        if (profile.about.isNotEmpty) padded(ExpandableText(profile.about), 14),
        if (social && _mine) ...[const SizedBox(height: 16), const StoryRow()],
        if (profile.anime case final figures?)
          padded(
            _Figures('Anime', figures, 'episodes', Icons.play_circle_rounded),
            16,
          ),
        if (profile.manga case final figures?)
          padded(
            _Figures('Manga', figures, 'chapters', Icons.menu_book_rounded),
            10,
          ),
        if (profile.genres.isNotEmpty)
          padded(
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final genre in profile.genres)
                  Chip(label: Text('${genre.name} ${genre.count}')),
              ],
            ),
            14,
          ),
        padded(
          Card(
            child: Column(
              children: [
                if (_mine)
                  _Link(
                    Icons.favorite_rounded,
                    'Favourites',
                    'Titles, characters and people you love',
                    () => context.push(Routes.favourites),
                  ),
                if (_mine)
                  _Link(
                    Icons.insights_rounded,
                    'Statistics',
                    'Your habits, also on this device',
                    () => context.push(Routes.statistics),
                  ),
                if (social) ...[
                  _Link(
                    Icons.person_add_alt_rounded,
                    'Following',
                    _mine
                        ? 'Their stories show on Home'
                        : 'Whom ${profile.account.name} follows',
                    () => context.push(
                      Routes.peopleOf(profile.account.id, followers: false),
                    ),
                  ),
                  _Link(
                    Icons.group_rounded,
                    'Followers',
                    _mine
                        ? 'Who sees what you do'
                        : 'Who follows ${profile.account.name}',
                    () => context.push(
                      Routes.peopleOf(profile.account.id, followers: true),
                    ),
                  ),
                ],
                if (_mine)
                  _Link(
                    Icons.sync_rounded,
                    'Account and tracking',
                    'What ${tracker.name} is told',
                    () => context.push(
                      Routes.openSettings(SettingsTopic.tracking),
                    ),
                  ),
              ],
            ),
          ),
          16,
        ),
        if (!social)
          padded(
            Text(
              '${tracker.name} does not tell apps about friends, so there are '
              'no stories from there. With AniList there are.',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            12,
          ),
        for (final (name, titles) in [
          ('Favourite anime', profile.favouriteAnime),
          ('Favourite manga', profile.favouriteManga),
        ])
          if (titles.isNotEmpty) ...[
            SectionTitle(name),
            TitleShelf(
              count: titles.length,
              itemBuilder: (index) => MediaTile(titles[index], from: name),
            ),
          ],
        if (lately.isNotEmpty) ...[
          const SectionTitle('Lately'),
          for (final story in lately.take(20)) _Activity(story),
        ],
      ],
    );
  }

  /// The avatar opens what they did in the last days, like on Home.
  Widget _withRing(BuildContext context, WidgetRef ref, List<Story> lately) {
    final avatar = AccountAvatar(profile.account, size: 76);
    final edge = DateTime.now().subtract(storyLife);
    final fresh = [
      for (final story in lately.reversed)
        if (story.at.isAfter(edge)) story,
    ];
    if (fresh.isEmpty) return avatar;
    final reel = Reel(profile.account, fresh);
    final seen = readSeen(ref.setting(Settings.seenStories));
    return Pressable(
      label: 'What ${profile.account.name} did',
      onTap: () => showStories(context, [reel], 0),
      child: StoryRing(
        fresh: reel.newest > (seen[profile.account.id] ?? 0),
        count: fresh.length,
        child: avatar,
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.title, this.subtitle, this.onTap);

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

class _Figures extends StatelessWidget {
  const _Figures(this.title, this.figures, this.unit, this.icon);

  final String title;
  final ProfileFigures figures;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minutes = figures.minutes;
    final mean = figures.meanScore;
    final facts = [
      (formatCount(figures.units), unit),
      if (minutes != null)
        minutes >= 2880
            ? ((minutes / 1440).toStringAsFixed(1), 'days')
            : ('${(minutes / 60).round()}', 'hours'),
      if (mean != null) ('${mean.round()}%', 'mean score'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(
                    '${figures.titles} titles',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            for (final (value, label) in facts)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Column(
                  children: [
                    Text(value, style: theme.textTheme.titleLarge),
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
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

class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton(
    this.community,
    this.trackerId,
    this.profile, {
    super.key,
  });

  final Community community;
  final String trackerId;
  final Profile profile;

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  late var _follows = widget.profile.isFollowed;
  var _busy = false;

  Future<void> _toggle() async {
    setState(() => _busy = true);
    try {
      _follows = await ref
          .read(signInProvider(widget.trackerId).notifier)
          .withToken(
            (s) => widget.community.follow(s.token, widget.profile.account.id),
          );
      ref.invalidate(storiesProvider);
    } on Exception catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => _follows
      ? OutlinedButton(
          onPressed: _busy ? null : _toggle,
          child: const Text('Following'),
        )
      : FilledButton(
          onPressed: _busy ? null : _toggle,
          child: const Text('Follow'),
        );
}

class _Activity extends ConsumerWidget {
  const _Activity(this.story);

  final Story story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = story.media;
    final title = media == null ? null : ref.watch(titleOfProvider)(media);
    final link = story.link;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(10, 6, 16, 6),
          minVerticalPadding: 6,
          leading: media == null
              ? const SizedBox(
                  width: 42,
                  child: Icon(Icons.chat_bubble_outline_rounded),
                )
              : SizedBox(
                  width: 42,
                  child: CoverImage(
                    cover: media.cover,
                    title: title!,
                    radius: 10,
                  ),
                ),
          title: Text(
            title ?? story.text,
            maxLines: media == null ? 4 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            [
              if (media != null) story.text,
              timeAgo(story.at),
              if (story.likes > 0)
                '${story.likes} ${story.likes == 1 ? 'like' : 'likes'}',
            ].join(', '),
          ),
          onTap: media != null
              ? () => context.push(Routes.media(media.type, media.ids.anilist))
              : link == null
              ? null
              : () => launchUrl(link, mode: LaunchMode.externalApplication),
        ),
      ),
    );
  }
}
