import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/card_style.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/downloads/downloads.dart';
import '../../core/net/offline.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/accounts.dart';
import '../../core/tracking/device_list.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../about/words_page.dart';
import '../accounts/account_avatar.dart';
import '../accounts/sign_in_sheet.dart';
import 'settings_news.dart';
import 'settings_topic.dart';

/// The way to every page of settings, and the switches used most.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  static const _groups = {
    'Watch and read': [
      SettingsTopic.appearance,
      SettingsTopic.player,
      SettingsTopic.reader,
      SettingsTopic.library,
      SettingsTopic.extensions,
      SettingsTopic.downloads,
    ],
    'You and Hoshi': [
      SettingsTopic.tracking,
      SettingsTopic.notifications,
      SettingsTopic.data,
      SettingsTopic.privacy,
      SettingsTopic.advanced,
      SettingsTopic.about,
    ],
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final main = ref.watch(mainTrackerProvider);
    final tracker = main is DeviceList
        ? ref.watch(offeredTrackerProvider)
        : main;
    var index = 0;
    return PageColumn(
      child: SingleChildScrollView(
        child: Column(
          children: [
            const PageHeader(title: 'Settings'),
            Entrance(child: _AccountCard(tracker)),
            const SizedBox(height: 10),
            const Entrance(index: 1, child: _QuickSwitches()),
            for (final MapEntry(key: name, value: topics)
                in _groups.entries) ...[
              SectionTitle(name),
              Entrance(
                index: 2 + index++,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: gutter),
                  child: Card(
                    child: Column(
                      children: [for (final topic in topics) _TopicRow(topic)],
                    ),
                  ),
                ),
              ),
            ],
            const _SupportDoor(),
            const BottomClearance(),
          ],
        ),
      ),
    );
  }
}

/// The way to the page “Support us”, after everything that is of use.
class _SupportDoor extends StatelessWidget {
  const _SupportDoor();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
      child: Card(
        color: colors.primaryContainer,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(20, 6, 14, 6),
          textColor: colors.onPrimaryContainer,
          iconColor: colors.onPrimaryContainer,
          leading: const Icon(Icons.favorite_rounded),
          title: Text(AboutTopic.support.title),
          subtitle: const Text('Do you like Hoshi? Help it grow'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(Routes.about(AboutTopic.support)),
        ),
      ),
    );
  }
}

class _TopicRow extends ConsumerWidget {
  const _TopicRow(this.topic);

  final SettingsTopic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final all = ref.watch(settingsNewsProvider);
    final news = switch (topic) {
      SettingsTopic.about => all.update,
      SettingsTopic.downloads => all.downloads,
      _ => null,
    };
    final busy = topic == SettingsTopic.downloads && all.busy;
    return ListTile(
      tileColor: news == null ? null : colors.primary.withValues(alpha: .1),
      contentPadding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: news == null ? colors.secondaryContainer : colors.primary,
          borderRadius: context.corner(14),
        ),
        child: Icon(
          topic.icon,
          color: news == null ? colors.primary : colors.onPrimary,
          size: 22,
        ),
      ),
      title: Text(topic.title),
      titleTextStyle: Theme.of(context).textTheme.titleMedium,
      subtitle: Text(
        news ??
            (topic == SettingsTopic.downloads ? all.resting : null) ??
            topic.summary,
        style: TextStyle(
          color: news == null ? colors.onSurfaceVariant : colors.primary,
          fontWeight: news == null ? null : FontWeight.w700,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                value: all.progress,
                backgroundColor: colors.outlineVariant,
              ),
            )
          else if (news != null)
            Badge(smallSize: 10, backgroundColor: colors.primary),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: () => context.go(Routes.settingsOf(topic)),
    );
  }
}

/// What is wanted most often, without a page in between.
class _QuickSwitches extends ConsumerWidget {
  const _QuickSwitches();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incognito = ref.setting(Settings.incognito);
    final offline = ref.watch(offlineProvider);
    final downloads = ref.watch(downloadsProvider).value ?? const [];
    final news = ref.watch(settingsNewsProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: _Quick(
                  icon: Icons.insights_rounded,
                  label: 'Statistics',
                  note: 'Your habits',
                  onTap: () => context.push(Routes.statistics),
                ),
              ),
              Expanded(
                child: _Quick(
                  icon: Icons.download_rounded,
                  label: 'Downloads',
                  marked: news.downloads != null,
                  progress: news.busy ? news.progress : null,
                  note:
                      news.downloads ??
                      news.resting ??
                      (downloads.isEmpty
                          ? 'None yet'
                          : '${downloads.length} kept'),
                  onTap: () => context.push(Routes.downloads),
                ),
              ),
            ],
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: _Quick(
                  icon: Icons.visibility_off_rounded,
                  label: 'Incognito',
                  note: incognito ? 'Leaves no trace' : 'Off',
                  selected: incognito,
                  onTap: () => ref.change(Settings.incognito, !incognito),
                ),
              ),
              Expanded(
                child: _Quick(
                  icon: Icons.cloud_off_rounded,
                  label: 'Offline',
                  note: offline == Offline.forced
                      ? 'No connection'
                      : offline.isOn
                      ? 'Only what is here'
                      : 'Off',
                  selected: offline.isOn,
                  onTap: () => offline == Offline.forced
                      ? showMessage(context, 'There is no connection')
                      : ref.change(Settings.offline, !offline.isOn).ignore(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick({
    required this.icon,
    required this.label,
    required this.note,
    required this.onTap,
    this.selected,
    this.marked = false,
    this.progress,
  });

  /// Whether there is something to look at, and how far that is.
  final bool marked;
  final double? progress;
  final IconData icon;
  final String label;
  final String note;
  final VoidCallback onTap;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final on = selected ?? false;
    final outlined = CardStyle.of(context).surface == CardSurface.outlined;
    return Pressable(
      onTap: onTap,
      selected: selected,
      label: '$label, $note',
      radius: cornerRadius,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.standard),
        curve: Motion.settle,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: on
              ? colors.primary
              : marked
              ? Color.alphaBlend(
                  colors.primary.withValues(alpha: .14),
                  colors.surfaceContainer,
                )
              : outlined
              ? colors.surfaceContainer.withValues(alpha: 0)
              : colors.surfaceContainer,
          border: marked
              ? Border.all(color: colors.primary, width: 1.4)
              : outlined && !on
              ? Border.all(color: colors.outline, width: 1.4)
              : null,
          borderRadius: context.corner(cornerRadius),
        ),
        child: Row(
          children: [
            if (progress == null)
              Icon(icon, color: on ? colors.onPrimary : colors.primary)
            else
              Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    constraints: BoxConstraints.tight(const Size.square(30)),
                    strokeWidth: 3,
                    value: progress,
                    backgroundColor: colors.outlineVariant,
                  ),
                  Icon(icon, size: 16, color: colors.primary),
                ],
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: on ? colors.onPrimary : null,
                    ),
                  ),
                  Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: on ? colors.onPrimary : colors.onSurfaceVariant,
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

/// Who is signed in, or an invitation.
class _AccountCard extends ConsumerWidget {
  const _AccountCard(this.tracker);

  final Tracker tracker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(signInProvider(tracker.id)).value?.account;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
          leading: account == null
              ? const CircleAvatar(
                  radius: 24,
                  child: Icon(Icons.person_rounded),
                )
              : AccountAvatar(account, size: 48),
          title: Text(account?.name ?? tracker.name),
          titleTextStyle: Theme.of(context).textTheme.titleMedium,
          subtitle: Text(
            account == null
                ? 'If you like. Your list is on this device'
                : 'Your profile at ${tracker.name}',
          ),
          trailing: account == null
              ? FilledButton(
                  onPressed: () => showSignIn(context, tracker),
                  child: const Text('Connect'),
                )
              : const Icon(Icons.chevron_right_rounded),
          onTap: account == null ? null : () => context.push(Routes.profile),
        ),
      ),
    );
  }
}
