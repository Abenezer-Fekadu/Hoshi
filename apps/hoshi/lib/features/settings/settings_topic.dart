import 'package:material_ui/material_ui.dart';

/// The pages of the settings, in the order they are listed.
enum SettingsTopic {
  appearance(
    'Appearance',
    'Theme, cards, movement, vibration',
    Icons.palette_rounded,
  ),
  library(
    'Library and lists',
    'What Home shows, your categories',
    Icons.collections_bookmark_rounded,
  ),
  player(
    'Player',
    'Skipping openings and filler, speed, TV',
    Icons.play_circle_rounded,
  ),
  servers(
    'Servers',
    'Where episodes come from, languages, DNS',
    Icons.dns_rounded,
  ),
  reader(
    'Reader',
    'Layout, direction, paper, tapping',
    Icons.menu_book_rounded,
  ),
  extensions(
    'Extensions',
    'Which to ask first, and what comes next',
    Icons.extension_rounded,
  ),
  downloads(
    'Downloads',
    'Where they are, other apps, quality',
    Icons.download_rounded,
  ),
  tracking('Tracking', 'Your account and when it is told', Icons.sync_rounded),
  notifications(
    'Notifications',
    'Releases, announcements, downloads',
    Icons.notifications_rounded,
  ),
  data(
    'Data and storage',
    'Backup, restore, storage, history',
    Icons.inventory_2_rounded,
  ),
  privacy(
    'Security and privacy',
    'Incognito mode, app lock, PIN',
    Icons.shield_rounded,
  ),
  permissions(
    'Permissions',
    'What Hoshi may do on this device, and why',
    Icons.verified_user_rounded,
  ),
  advanced(
    'Advanced',
    'Log, network, looking for problems',
    Icons.build_rounded,
  ),
  about('About', 'Version, questions, privacy, developer', Icons.info_rounded);

  const SettingsTopic(this.title, this.summary, this.icon);

  final String title;
  final String summary;
  final IconData icon;
}
