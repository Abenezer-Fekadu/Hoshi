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
import '../settings/settings_topic.dart';
import 'notice_list.dart';

/// Leads to the page below, with a mark while there is something unseen.
class NewUnitsButton extends ConsumerWidget {
  const NewUnitsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unseen =
        (ref.watch(newUnitsProvider).value ?? const [])
            .where((unit) => !unit.seen)
            .length +
        (ref.watch(noticesProvider).value ?? const [])
            .where((notice) => !notice.seen)
            .length;
    return Badge.count(
      count: unseen,
      isLabelVisible: unseen > 0,
      child: FloatingIconButton(
        icon: Icons.notifications_rounded,
        label: unseen == 0 ? 'New for you' : 'New for you: $unseen',
        onTap: () => context.push(Routes.news),
      ),
    );
  }
}

/// Episodes and chapters that came out lately.
class NewUnitsPage extends ConsumerStatefulWidget {
  const NewUnitsPage({super.key, this.notices = false});

  /// Whether to begin with the announcements.
  final bool notices;

  @override
  ConsumerState<NewUnitsPage> createState() => _NewUnitsPageState();
}

class _NewUnitsPageState extends ConsumerState<NewUnitsPage> {
  /// Which ones had not been seen when the page was opened. They keep their
  /// mark until it is closed.
  final _fresh = <int>{};
  final _freshNotices = <String>{};

  late var _notices = widget.notices;

  @override
  void initState() {
    super.initState();
    // Also when all of it was seen before: the notifications may still be
    // there.
    _see();
  }

  /// Opening the page is enough. Nobody should have to visit both halves of it
  /// to get rid of the mark on Home.
  void _see() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) ref.read(releasesProvider.notifier).markAllSeen().ignore();
  });

  @override
  Widget build(BuildContext context) {
    final checking = ref.watch(releasesProvider);
    final on = MediaType.values.any((t) => ref.setting(Settings.notify(t)));
    final checks = ref.watch(preferencesProvider.select(wantsChecks));
    final value = ref.watch(newUnitsProvider);
    final units = value.value;
    final unseen = [
      for (final unit in units ?? const <NewUnit>[])
        if (!unit.seen) unit.id,
    ];
    final unseenNotices = [
      for (final notice
          in ref.watch(noticesProvider).value ?? const <StoredNotice>[])
        if (!notice.seen) notice.id,
    ];
    if (unseen.isNotEmpty || unseenNotices.isNotEmpty) {
      _fresh.addAll(unseen);
      _freshNotices.addAll(unseenNotices);
      _see();
    }
    // A check that ends while the page is open tells the system as well.
    ref.listen(releasesProvider, (before, now) {
      if ((before ?? false) && !now) _see();
    });
    String label(String name, int count) => count == 0 ? name : '$name $count';

    void openSettings() =>
        context.go(Routes.settingsOf(SettingsTopic.notifications));

    return Scaffold(
      body: PageColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'New for you',
              back: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  if (checks)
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
                    icon: Icons.tune_rounded,
                    label: 'Notification settings',
                    onTap: openSettings,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PillSwitch(
                  options: {
                    false: label('Releases', _fresh.length),
                    true: label('Announcements', _freshNotices.length),
                  },
                  optionWidth: 140,
                  value: _notices,
                  onChanged: (on) => setState(() => _notices = on),
                ),
              ),
            ),
            if (_notices)
              Expanded(child: NoticeList(fresh: _freshNotices))
            else
              Expanded(
                child: AsyncView(
                  value: value,
                  data: (units) => units.isEmpty
                      ? MessageView(
                          icon: Icons.notifications_rounded,
                          title: on ? 'Nothing new yet' : 'Never miss one',
                          message: on
                              ? 'New episodes and chapters of what you follow '
                                    'appear here.'
                              : 'Hoshi can tell you when there is a new episode '
                                    'or chapter of what you follow.',
                          action: on
                              ? null
                              : FilledButton(
                                  onPressed: openSettings,
                                  child: const Text('Choose what for'),
                                ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.only(
                            bottom: BottomClearance.of(context),
                          ),
                          itemCount: units.length,
                          itemBuilder: (context, index) {
                            final unit = units[index];
                            final day = formatDay(context, unit.foundAt);
                            return Column(
                              key: ValueKey(unit.id),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (index == 0 ||
                                    day !=
                                        formatDay(
                                          context,
                                          units[index - 1].foundAt,
                                        ))
                                  SectionTitle(day),
                                Entrance(
                                  index: index,
                                  child: _Row(
                                    unit,
                                    fresh: _fresh.contains(unit.id),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Looks and says how it went.
Future<void> checkNow(BuildContext context, WidgetRef ref) async {
  String message;
  try {
    final result = await ref.read(releasesProvider.notifier).check();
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
