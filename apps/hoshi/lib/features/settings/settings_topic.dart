import 'package:material_ui/material_ui.dart';

/// The pages of the settings, in the order they are listed. Their names are in
/// addresses, so they stay as they are.
enum SettingsTopic {
  appearance(
    'Appearance',
    'Theme, cards, bar, movement',
    Icons.palette_rounded,
  ),
  player(
    'Player',
    'Skipping, gestures, subtitles, TV',
    Icons.play_circle_rounded,
  ),
  reader('Reader', 'Layout, direction, taps, colours', Icons.menu_book_rounded),
  library(
    'Library',
    'Home, categories, files',
    Icons.collections_bookmark_rounded,
  ),
  extensions(
    'Extensions',
    'Which to ask first, servers',
    Icons.extension_rounded,
  ),
  downloads(
    'Downloads',
    'Folder, speed, data saver, offline',
    Icons.download_rounded,
  ),
  tracking('Tracking', 'Accounts and your lists', Icons.sync_rounded),
  notifications(
    'Notifications',
    'Releases, news, downloads',
    Icons.notifications_rounded,
  ),
  data('Data', 'Backup, space, history', Icons.inventory_2_rounded),
  privacy('Privacy', 'Incognito, app lock, permissions', Icons.shield_rounded),
  advanced('Advanced', 'Log, repairs, reset', Icons.build_rounded),
  about('About', 'Version, help, shortcuts', Icons.info_rounded);

  const SettingsTopic(this.title, this.summary, this.icon);

  final String title;
  final String summary;
  final IconData icon;
}
