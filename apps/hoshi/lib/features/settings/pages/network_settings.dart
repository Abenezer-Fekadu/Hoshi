import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/net/data_saver.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/floating_sheet.dart';
import '../settings_widgets.dart';

/// How much Hoshi loads, whether it does at all, and who shows it the way.
class NetworkSettings extends ConsumerWidget {
  const NetworkSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saves = ref.watch(savesDataProvider);
    return SettingsPart([
      SettingsSection(
        'Data saver',
        [
          PillRow(
            Settings.dataSaver,
            saves ? 'On right now' : 'Load less',
            {
              for (final when in DataSaver.values)
                if (knowsMobileData || when != DataSaver.mobile)
                  when: when.label,
            },
            icon: Icons.data_saver_on_rounded,
            width: 92,
          ),
        ],
        note:
            'Takes smaller covers, leaves out wide pictures, loads one page of '
            'a chapter ahead, and begins videos in 480p or less. You can still '
            'choose a better quality in the player. Downloads keep the quality '
            'you chose for them.',
      ),
      SettingsSection('Without a connection', [
        const ToggleRow(
          Settings.offline,
          'Offline mode',
          icon: Icons.cloud_off_rounded,
          subtitle: 'Only what is on this device',
        ),
        if (knowsMobileData)
          const ToggleRow(
            Settings.offlineAlone,
            'Go offline by itself',
            icon: Icons.signal_wifi_connected_no_internet_4_rounded,
            subtitle: 'While there is no connection',
          ),
      ], note: 'What you finish offline goes to your list once you are back.'),
      SettingsSection(
        'Finding sites',
        [
          LinkRow(
            'DNS over HTTPS',
            icon: Icons.travel_explore_rounded,
            subtitle: ref.setting(Settings.nameLookup).label,
            onTap: () => showFloatingSheet<void>(
              context,
              title: 'DNS over HTTPS',
              subtitle: 'Who tells Hoshi where a site is',
              icon: Icons.travel_explore_rounded,
              builder: (_) => const _Lookup(),
            ),
          ),
        ],
        note:
            'Helps when your provider does not let you find a site. It is '
            'used for extensions, pages, covers and downloads. The video '
            'player makes its own connections and does not use it. '
            'Cloudflare, Google or Quad9 then see which sites are asked for.',
      ),
    ]);
  }
}

class _Lookup extends ConsumerWidget {
  const _Lookup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.nameLookup);
    final colors = Theme.of(context).colorScheme;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final option in NameLookup.values)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: Text(option.label),
            subtitle: Text(option.note),
            selected: option == chosen,
            trailing: option == chosen
                ? Icon(Icons.check_rounded, color: colors.primary)
                : null,
            onTap: () {
              ref.change(Settings.nameLookup, option).ignore();
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
