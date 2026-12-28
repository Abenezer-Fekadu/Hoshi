import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/releases/notices.dart';
import '../../core/releases/notifications.dart';
import '../../core/releases/releases.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../calendar/calendar_page.dart';
import '../settings/settings_topic.dart';
import 'notice_list.dart';

/// Leads to the page below, with how much of it is new.
class UpdatesButton extends ConsumerWidget {
  const UpdatesButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unseen = ref.watch(unseenProvider);
    return Badge.count(
      count: unseen,
      isLabelVisible: unseen > 0,
      child: FloatingIconButton(
        icon: Icons.new_releases_rounded,
        label: unseen == 0 ? 'Updates' : 'Updates: $unseen new',
        onTap: () => context.push(Routes.news),
      ),
    );
  }
}

enum _View { latest, calendar, news }

/// Episodes and chapters that came out lately, a calendar of them, and what
/// was announced.
class NewUnitsPage extends ConsumerStatefulWidget {
  const NewUnitsPage({super.key, this.notices = false});

  /// Whether to begin with the announcements.
  final bool notices;

  @override
  ConsumerState<NewUnitsPage> createState() => _NewUnitsPageState();
}

class _NewUnitsPageState extends ConsumerState<NewUnitsPage> {
  /// Which ones had not been seen when the page was opened. They keep their
  /// mark until there are others.
  final _fresh = <int>{};
  final _freshNotices = <String>{};

  /// The page is kept while another one is on top. What is found then has not
  /// been seen.
  var _wasAway = false;

  late var _view = widget.notices ? _View.news : _View.latest;
  MediaType? _type;

  @override
  void initState() {
    super.initState();
    // Also when all of it was seen before: the notifications may still be
    // there.
    _see();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(releasesProvider.notifier)
          .checkIfOld()
          .catchError(
            (Object error) => debugPrint('Did not look for updates: $error'),
          );
    });
  }

  /// Opening the page is enough. Nobody should have to visit both halves of it
  /// to get rid of the mark.
  void _see() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) ref.read(releasesProvider.notifier).markAllSeen().ignore();
  });

  void _openSettings() =>
      context.go(Routes.settingsOf(SettingsTopic.notifications));

  @override
  Widget build(BuildContext context) {
    final visible = TickerMode.valuesOf(context).enabled;
    final checking = ref.watch(releasesProvider);
    final value = ref.watch(newUnitsProvider);
    final unseen = [
      for (final unit in value.value ?? const <NewUnit>[])
        if (!unit.seen) unit.id,
    ];
    final unseenNotices = [
      for (final notice
          in ref.watch(noticesProvider).value ?? const <StoredNotice>[])
        if (!notice.seen) notice.id,
    ];
    if (!visible) {
      _wasAway = true;
    } else if (unseen.isNotEmpty || unseenNotices.isNotEmpty) {
      if (_wasAway) {
        _fresh.clear();
        _freshNotices.clear();
        _wasAway = false;
      }
      _fresh.addAll(unseen);
      _freshNotices.addAll(unseenNotices);
      _see();
    }
    // A check that ends while the page is open tells the system as well.
    ref.listen(releasesProvider, (before, now) {
      if ((before ?? false) && !now && visible) _see();
    });
    String label(String name, int count) => count == 0 ? name : '$name $count';

    final page = PageColumn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Updates',
            back: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                checking
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        ),
                      )
                    : FloatingIconButton(
                        icon: Icons.refresh_rounded,
                        label: 'Look now',
                        onTap: () => checkNow(context, ref),
                      ),
                FloatingIconButton(
                  icon: Icons.notifications_rounded,
                  label: 'Notification settings',
                  onTap: _openSettings,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PillSwitch(
                options: {
                  _View.latest: label('Latest', _fresh.length),
                  _View.calendar: 'Calendar',
                  _View.news: label('News', _freshNotices.length),
                },
                optionWidth: 112,
                value: _view,
                onChanged: (view) => setState(() => _view = view),
              ),
            ),
          ),
          Expanded(
            child: switch (_view) {
              _View.latest => _latest(value),
              _View.calendar => CalendarView(
                span: Settings.updatesSpan,
                mine: true,
                onRefresh: () => checkNow(context, ref),
              ),
              _View.news => NoticeList(fresh: _freshNotices),
            },
          ),
        ],
      ),
    );
    return Scaffold(body: page);
  }

  Widget _latest(AsyncValue<List<NewUnit>> value) => RefreshIndicator(
    onRefresh: () => checkNow(context, ref),
    child: AsyncView(
      value: value,
      data: (all) {
        final units = [
          for (final unit in all)
            if (_type == null || unit.type == _type) unit,
        ];
        final told = MediaType.values.any(
          (t) => ref.setting(Settings.notify(t)),
        );
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _filters(context)),
            if (units.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: MessageView(
                  icon: Icons.new_releases_rounded,
                  title: all.isEmpty
                      ? 'Nothing came out lately'
                      : 'Nothing of this kind lately',
                  message:
                      'New episodes and chapters of what you follow or saved '
                      'appear here.',
                  action: told
                      ? null
                      : OutlinedButton(
                          onPressed: _openSettings,
                          child: const Text('Get notifications'),
                        ),
                ),
              )
            else
              SliverList.builder(
                itemCount: units.length,
                itemBuilder: (context, index) {
                  final unit = units[index];
                  final day = formatDay(context, unit.foundAt);
                  return Column(
                    key: ValueKey(unit.id),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (index == 0 ||
                          day != formatDay(context, units[index - 1].foundAt))
                        SectionTitle(day),
                      Entrance(
                        index: index < 10 ? index : 0,
                        child: _Row(unit, fresh: _fresh.contains(unit.id)),
                      ),
                    ],
                  );
                },
              ),
            const SliverToBoxAdapter(child: BottomClearance()),
          ],
        );
      },
    ),
  );

  Widget _filters(BuildContext context) {
    final last = CheckResult.parse(
      ref.watch(preferencesProvider.select((p) => p.get(Settings.lastCheck))),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PillSwitch<MediaType?>(
            options: const {
              null: 'All',
              MediaType.anime: 'Anime',
              MediaType.manga: 'Manga',
            },
            optionWidth: 66,
            value: _type,
            onChanged: (type) => setState(() => _type = type),
          ),
          if (last != null)
            Text(
              [
                'Checked ${formatMoment(context, last.at)}',
                if (last.failed > 0) '${last.failed} did not answer',
              ].join('\n'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// Looks and says how it went.
Future<void> checkNow(BuildContext context, WidgetRef ref) async {
  String message;
  try {
    final result = await ref.read(releasesProvider.notifier).checkAll();
    message = switch (result) {
      CheckResult(found: 0, failed: 0) => 'Nothing new',
      CheckResult(found: 0, :final failed) =>
        'Nothing new. $failed could not be checked',
      CheckResult(:final found) => '$found new',
    };
  } on Object catch (error) {
    message = errorMessage(error);
  }
  if (context.mounted) showMessage(context, message);
}

class _Row extends ConsumerWidget {
  const _Row(this.unit, {required this.fresh});

  final NewUnit unit;
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
      child: Card(
        child: Dismissible(
          key: ValueKey(unit.id),
          background: ColoredBox(color: colors.surfaceContainerHighest),
          onDismissed: (_) =>
              ref.read(releasesProvider.notifier).forget(unit).ignore(),
          child: InkWell(
            onTap: () => context.push(newUnitRoute(unit)),
            child: SizedBox(
              height: 84,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: CoverImage(
                      cover: unit.cover,
                      title: unit.name,
                      radius: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unit.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          unit.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fresh
                                ? colors.primary
                                : colors.onSurfaceVariant,
                            fontWeight: fresh ? FontWeight.w700 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (fresh)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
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
      ),
    );
  }
}

String newUnitRoute(NewUnit unit) => unit.sourceId == catalogueId
    ? Routes.media(unit.type, int.parse(unit.entryId))
    : Routes.title(unit.key);

/// Where a notification leads. See `payloadOf`.
String notificationRoute(String payload) {
  try {
    return switch (payload.split('|')) {
      ['media', final type, final id] => Routes.media(
        MediaType.parse(type),
        int.parse(id),
      ),
      ['title', final type, final source, final entry] => Routes.title((
        sourceId: Uri.decodeComponent(source),
        entryId: Uri.decodeComponent(entry),
        type: MediaType.parse(type),
      )),
      [noticesPayload] => Routes.newsOf(notices: true),
      [downloadsPayload] => Routes.downloads,
      _ => Routes.news,
    };
  } on FormatException {
    return Routes.news;
  }
}
