import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/card_style.dart';
import '../../../app/theme.dart';
import '../../../core/preferences/preferences.dart';
import '../settings_widgets.dart';

/// The bar at the bottom, and where Hoshi begins. The bar itself is below this
/// page, so every change can be seen at once.
class NavigationSettings extends ConsumerWidget {
  const NavigationSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPart([
    SettingsSection(
      'The bar',
      [
        PillRow(Settings.dockSize, 'Size', {
          for (final size in DockSize.values) size: size.label,
        }, icon: Icons.height_rounded),
        const ToggleRow(
          Settings.dockLabel,
          'Name of the page',
          icon: Icons.label_rounded,
        ),
        const ToggleRow(
          Settings.dockCounts,
          'Numbers and rings',
          icon: Icons.mark_chat_unread_rounded,
          subtitle: 'For updates and downloads',
        ),
        // It always stays on a wide screen.
        if (!isWide(context))
          const ToggleRow(
            Settings.dockHides,
            'Hide while scrolling down',
            icon: Icons.swipe_down_rounded,
          ),
        const ToggleRow(
          Settings.dockAgain,
          'Tap again for more',
          icon: Icons.ads_click_rounded,
        ),
      ],
      note:
          'Tapping the page you are on again does this. Home: switches between '
          'anime and manga. Discover and Extensions: search. History: opens '
          'the last title. Settings: incognito mode.',
    ),
    const SettingsSection(
      'Glass',
      [
        PercentRow(
          Settings.solid,
          'How solid it is',
          icon: Icons.blur_on_rounded,
        ),
      ],
      note:
          'For the bar and the buttons that float over a page. Below 100% what '
          'is behind them shines through. The reader has its own, under '
          'Reader. Glass asks more of a slow device.',
    ),
    SettingsSection('Pages', [
      PillRow(Settings.startPage, 'Open Hoshi on', {
        for (final page in StartPage.values) page: page.label,
      }, icon: Icons.rocket_launch_rounded),
    ], icon: Icons.home_rounded),
  ]);
}
