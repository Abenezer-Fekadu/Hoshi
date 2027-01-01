import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../../app/links.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/tracking/accounts.dart';
import '../../../core/tracking/progress_sync.dart';
import '../../../core/widgets/floating.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../../../core/widgets/message_view.dart';
import '../../about/help.dart';
import '../../accounts/account_avatar.dart';
import '../../accounts/sign_in_sheet.dart';
import '../../home/arrange_sheet.dart';
import '../list_transfer_section.dart';
import '../settings_widgets.dart';

class TrackingPage extends ConsumerWidget {
  const TrackingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(pendingCountProvider).value ?? 0;
    final connected = ref.watch(connectedTrackersProvider);
    final incognito = ref.setting(Settings.incognito);
    return SettingsScaffold(
      title: 'Tracking',
      help: HelpTopic.tracking,
      children: [
        SettingsSection(
          'Accounts',
          [
            for (final tracker in ref.watch(trackersProvider))
              _Account(tracker),
            if (connected.length > 1) const _MainTracker(),
          ],
          note: connected.length > 1
              ? 'What you change in Hoshi goes to '
                    '${connected.map((t) => t.name).join(' and ')}. A list '
                    'that is further along is never set back.'
              : connected.isEmpty
              ? 'You need none. Your list is on this device until you connect '
                    'one, and you can take it along then.'
              : 'You can connect both. Hoshi then keeps them up to date '
                    'together.',
          icon: Icons.person_rounded,
        ),
        SettingsSection(
          'Keeping your list up to date',
          [
            ToggleRow(
              Settings.updateLists,
              'When I finish something',
              icon: Icons.sync_rounded,
              subtitle: incognito
                  ? 'Paused while incognito mode is on'
                  : 'Counts the episode or chapter',
            ),
            if (ref.setting(Settings.updateLists)) ...[
              const ToggleRow(
                Settings.askToUpdate,
                'Ask me for each title first',
                icon: Icons.question_answer_rounded,
              ),
              if (ref.setting(Settings.askToUpdate))
                LinkRow(
                  'Forget my answers',
                  subtitle: 'And ask again',
                  trailing: null,
                  icon: Icons.restart_alt_rounded,
                  onTap: () async {
                    await ref
                        .read(preferencesProvider.notifier)
                        .forgetUpdateAnswers();
                    if (context.mounted) {
                      showMessage(context, 'Hoshi will ask again');
                    }
                  },
                ),
              const ToggleRow(
                Settings.completeAlone,
                'Move finished titles to completed',
                icon: Icons.done_all_rounded,
                subtitle: 'After the last episode or chapter',
              ),
              const ToggleRow(
                Settings.rateFinished,
                'Ask for a score at the end',
                icon: Icons.star_rounded,
              ),
              const ToggleRow(
                Settings.trackZero,
                'Chapter 0 counts as a start',
                icon: Icons.flag_rounded,
                subtitle: 'Puts the title on your list',
              ),
            ],
            LinkRow(
              'Count as finished',
              subtitle:
                  'Episodes after '
                  '${(ref.setting(Settings.watchedAt) * 100).round()}%, '
                  'chapters after '
                  '${(ref.setting(Settings.readAt) * 100).round()}%',
              icon: Icons.percent_rounded,
              onTap: () => showFinishedAt(context),
            ),
            if (waiting > 0)
              LinkRow(
                waiting == 1
                    ? '1 title waits to be sent'
                    : '$waiting titles wait to be sent',
                subtitle: 'Tap to try now',
                trailing: null,
                icon: Icons.schedule_send_rounded,
                onTap: () async {
                  await ref.read(progressSyncProvider).send();
                  if (!context.mounted) return;
                  final left = await ref
                      .read(progressSyncProvider)
                      .watchPending()
                      .first;
                  if (context.mounted) {
                    showMessage(
                      context,
                      left == 0
                          ? 'Your list is up to date'
                          : 'Not everything could be sent. Is there a '
                                'connection?',
                    );
                  }
                },
              ),
          ],
          note:
              'You can always change your list by hand: with the button '
              'on a poster that names the next episode, by holding a poster, or on the page of a title. '
              'That needs no extension.',
        ),
        SettingsSection('Your lists in Hoshi', [
          LinkRow(
            'Lists on Home',
            icon: Icons.dashboard_customize_rounded,
            subtitle: 'Which ones, and in which order',
            onTap: () => showArrangeHome(context),
          ),
        ]),
        const ListTransferSection(),
        if (canOpenLinks)
          SettingsSection(
            'Links',
            [
              LinkRow(
                'Open links in Hoshi',
                subtitle: 'From anilist.co and myanimelist.net',
                icon: Icons.link_rounded,
                trailing: Icons.open_in_new_rounded,
                onTap: () => openLinkSettings().catchError((Object _) {
                  if (context.mounted) {
                    showMessage(
                      context,
                      'Open the settings of Hoshi on your phone instead.',
                    );
                  }
                }),
              ),
            ],
            note:
                'Add both addresses under supported links on the page that '
                'opens. You can also share a link to a title from your browser and '
                'choose Hoshi, or paste it into the search on Discover.',
          ),
      ],
    );
  }
}

/// From where on something counts as finished. Also on the pages of the
/// player and the reader.
void showFinishedAt(BuildContext context) => showFloatingSheet<void>(
  context,
  title: 'Count as finished',
  subtitle: 'From there on it goes to your list',
  icon: Icons.percent_rounded,
  builder: (_) => const SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(8, 0, 8, 20),
    child: Column(
      children: [
        PercentRow(
          Settings.watchedAt,
          'An episode after',
          icon: Icons.smart_display_rounded,
        ),
        PercentRow(
          Settings.readAt,
          'A chapter after',
          icon: Icons.menu_book_rounded,
        ),
      ],
    ),
  ),
).ignore();

/// Which of several lists is the one on Home.
class _MainTracker extends ConsumerWidget {
  const _MainTracker();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ControlRow(
    title: 'Show my lists from',
    icon: Icons.home_rounded,
    child: PillSwitch(
      options: {
        for (final tracker in ref.watch(connectedTrackersProvider))
          tracker.id: tracker.name,
      },
      optionWidth: 120,
      value: ref.watch(mainTrackerProvider).id,
      onChanged: (id) => ref.change(Settings.mainTracker, id),
    ),
  );
}

class _Account extends ConsumerWidget {
  const _Account(this.tracker);

  final Tracker tracker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(signInProvider(tracker.id)).value?.account;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      leading: account == null
          ? const CircleAvatar(radius: 24, child: Icon(Icons.person_rounded))
          : AccountAvatar(account, size: 48),
      title: Text(account?.name ?? tracker.name),
      titleTextStyle: Theme.of(context).textTheme.titleMedium,
      subtitle: Text(
        account == null ? 'Not connected' : 'Connected to ${tracker.name}',
      ),
      trailing: account == null
          ? FilledButton(
              onPressed: () => showSignIn(context, tracker),
              child: const Text('Connect'),
            )
          : TextButton(
              onPressed: () async {
                if (await confirm(
                  context,
                  title: 'Sign out of ${tracker.name}?',
                  message:
                      'Your list stays at ${tracker.name}. Without any '
                      'account, Hoshi shows the one on this device.',
                  action: 'Sign out',
                  icon: Icons.logout_rounded,
                )) {
                  await ref.read(signInProvider(tracker.id).notifier).signOut();
                }
              },
              child: const Text('Sign out'),
            ),
    );
  }
}
