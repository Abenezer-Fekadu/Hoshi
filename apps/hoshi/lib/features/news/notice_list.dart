import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;
import 'package:tracker_api/tracker_api.dart' show NoticeKind;
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/releases/notices.dart';
import '../../core/releases/releases.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../settings/settings_topic.dart';

/// What AniList and MyAnimeList announced.
class NoticeList extends ConsumerStatefulWidget {
  const NoticeList({super.key});

  @override
  ConsumerState<NoticeList> createState() => _NoticeListState();
}

class _NoticeListState extends ConsumerState<NoticeList> {
  /// Not seen when the list was opened. They keep their mark until it closes.
  final _fresh = <String>{};

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(noticesProvider);
    final fresh = [
      for (final notice in value.value ?? const <StoredNotice>[])
        if (!notice.seen) notice.id,
    ];
    if (fresh.isNotEmpty) {
      _fresh.addAll(fresh);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(releasesProvider.notifier).markNoticesSeen().ignore(),
      );
    }
    final on = ref.watch(preferencesProvider.select(wantsNotices));
    return AsyncView(
      value: value,
      data: (notices) => notices.isEmpty
          ? MessageView(
              icon: Icons.campaign_rounded,
              title: on ? 'Nothing announced yet' : 'Hear about new seasons',
              message: on
                  ? 'What AniList and MyAnimeList announce appears here.'
                  : 'Hoshi can show what AniList tells you and the news of '
                        'MyAnimeList. You choose which.',
              action: on
                  ? null
                  : FilledButton(
                      onPressed: () => context.go(
                        Routes.settingsOf(SettingsTopic.notifications),
                      ),
                      child: const Text('Choose what'),
                    ),
            )
          : ListView.builder(
              padding: EdgeInsets.only(bottom: BottomClearance.of(context)),
              itemCount: notices.length,
              itemBuilder: (context, index) {
                final notice = notices[index];
                final day = formatDay(context, notice.at);
                return Column(
                  key: ValueKey(notice.id),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (index == 0 ||
                        day != formatDay(context, notices[index - 1].at))
                      SectionTitle(day),
                    _NoticeCard(notice, fresh: _fresh.contains(notice.id)),
                  ],
                );
              },
            ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard(this.notice, {required this.fresh});

  final StoredNotice notice;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final picture = Uri.tryParse(notice.picture ?? '');
    final wide = notice.kind == NoticeKind.news.name;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    void open() {
      if (notice.mediaId case final id?) {
        context.push(Routes.media(notice.mediaType!, id));
      } else if (Uri.tryParse(notice.link ?? '') case final link?
          when link.hasScheme) {
        launchUrl(link, mode: LaunchMode.externalApplication).ignore();
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (picture != null && picture.hasScheme) ...[
                  SizedBox(
                    width: 64,
                    child: CoverImage(
                      cover: RemoteFile(picture),
                      title: '',
                      radius: 12,
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        serviceOf(notice),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: fresh ? colors.primary : colors.outline,
                        ),
                      ),
                      Text(
                        notice.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (notice.body.isNotEmpty)
                        Text(
                          notice.body,
                          maxLines: wide ? 3 : 4,
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                    ],
                  ),
                ),
                if (fresh)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircleAvatar(
                      radius: 5,
                      backgroundColor: colors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
