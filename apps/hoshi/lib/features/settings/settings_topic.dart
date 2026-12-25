import 'package:material_ui/material_ui.dart';

/// The pages of the settings, in the order they are listed.
enum SettingsTopic {
  appearance(
    'Appearance',
    'Theme, colours, posters, names',
    Icons.palette_rounded,
  ),
  library(
    'Library and lists',
    'What Home shows, your own lists',
    Icons.collections_bookmark_rounded,
  ),
  player(
    'Player',
    'Skipping, speed, TV, gestures, subtitles',
    Icons.play_circle_rounded,
  ),
  servers(
    'Servers',
    'Where episodes come from, languages, DNS',
    Icons.dns_rounded,
  ),
  reader(
    'Reader',
    'Direction, paper, tapping, long strips',
    Icons.menu_book_rounded,
  ),
  extensions(
    'Extensions',
    'Which to ask first, updates, repositories',
    Icons.extension_rounded,
  ),
  downloads(
    'Downloads',
    'What is on this device, Wi-Fi, quality',
    Icons.download_rounded,
  ),
  tracking('Tracking', 'Your account and what it is told', Icons.sync_rounded),
  notifications(
    'Notifications',
    'Releases, announcements, downloads',
    Icons.notifications_rounded,
  ),
  data(
    'Data and storage',
    'Backup, restore, space, history',
    Icons.inventory_2_rounded,
  ),
  privacy(
    'Security and privacy',
    'Incognito mode, app lock',
    Icons.shield_rounded,
  ),
  advanced(
    'Advanced',
    'Log, network, looking for problems',
    Icons.build_rounded,
  ),
  about(
    'About',
    'Version, updates, release notes, licences',
    Icons.info_rounded,
  );

  const SettingsTopic(this.title, this.summary, this.icon);

  final String title;
  final String summary;
  final IconData icon;
}
