import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/card_style.dart';
import '../../../core/preferences/preferences.dart';
import '../settings_widgets.dart';

typedef _Row = (IconData icon, String does, List<String> keys);

/// Everything that can be pressed, clicked or swiped. Follows the settings, so
/// what is switched off is not here.
class ShortcutList extends ConsumerWidget {
  const ShortcutList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final touch = Platform.isAndroid || Platform.isIOS;
    final command = Platform.isMacOS ? '⌘' : 'Ctrl';
    final skip = plainNumber(ref.setting(Settings.seekStep));
    final hold = ref.setting(Settings.holdSpeed);
    bool on(Toggle toggle) => ref.setting(toggle);
    Widget section(
      IconData icon,
      String title,
      List<_Row> rows, {
      String? note,
    }) => SettingsSection(
      title,
      [for (final row in rows) _Shortcut(row)],
      icon: icon,
      note: note,
    );

    final keys = [
      section(Icons.keyboard_rounded, 'Keys anywhere', [
        (
          Icons.tab_rounded,
          'Home, Discover, History, Extensions, Settings',
          [command, '1 – 5'],
        ),
        (Icons.search_rounded, 'Search', [command, 'K']),
        (Icons.tune_rounded, 'Settings', [command, ',']),
        (Icons.keyboard_tab_rounded, 'Go through buttons', ['Tab']),
        (Icons.ads_click_rounded, 'Press a button', ['Enter']),
      ]),
      section(Icons.play_circle_rounded, 'Keys in the player', [
        (Icons.play_arrow_rounded, 'Play or pause', ['Space']),
        (Icons.fast_forward_rounded, '$skip seconds', ['←', '→']),
        (Icons.volume_up_rounded, 'Volume', ['↑', '↓']),
        (Icons.volume_off_rounded, 'Sound off', ['M']),
        (Icons.skip_next_rounded, 'Next episode', ['N']),
        if (Platform.isLinux || Platform.isWindows)
          (Icons.fullscreen_rounded, 'Full screen', ['F']),
        (Icons.close_rounded, 'Leave', ['Esc']),
      ]),
      section(Icons.auto_stories_rounded, 'Keys in the reader', [
        (Icons.auto_stories_rounded, 'Turn pages', ['←', '→', '↑', '↓']),
        (Icons.navigate_next_rounded, 'Next page', ['Space']),
        (Icons.zoom_in_rounded, 'Larger, smaller', ['+', '−']),
        (Icons.fit_screen_rounded, 'As large as it was', ['0']),
        (Icons.swipe_down_alt_rounded, 'Auto scroll', ['A']),
        (Icons.close_rounded, 'Leave', ['Esc']),
        if (Platform.isAndroid && on(Settings.volumeKeys))
          (Icons.volume_up_rounded, 'Turn pages', ['Volume']),
      ]),
    ];
    final gestures = [
      section(
        Icons.touch_app_rounded,
        touch ? 'Gestures anywhere' : 'Mouse and gestures',
        [
          (
            Icons.touch_app_rounded,
            'More about a poster, an episode or a chapter',
            [touch ? 'Hold' : 'Right click'],
          ),
          for (final (swipe, icon, way) in [
            (Settings.swipeRight, Icons.swipe_right_rounded, 'right'),
            (Settings.swipeLeft, Icons.swipe_left_rounded, 'left'),
          ])
            if (ref.setting(swipe) case final does
                when does != UnitSwipe.nothing)
              (
                icon,
                'An episode or chapter: ${does.label.toLowerCase()}',
                ['Slide $way'],
              ),
          (
            Icons.vertical_align_top_rounded,
            'To the top of a page',
            ['Tap its button in the bar'],
          ),
          if (on(Settings.dockAgain))
            (Icons.ads_click_rounded, 'Something more', ['Tap it again']),
        ],
        note:
            'More is, on Home: anime or manga. Discover and Extensions: search. '
            'History: the last title. Settings: incognito mode.',
      ),
      section(Icons.smart_display_rounded, 'Gestures in the player', [
        if (on(Settings.doubleTapSeek))
          (Icons.forward_10_rounded, '$skip seconds', ['Double tap at a side']),
        if (on(Settings.swipeControls)) ...[
          (Icons.brightness_6_rounded, 'Brightness', ['Swipe on the left']),
          (Icons.volume_up_rounded, 'Volume', ['Swipe on the right']),
        ],
        if (hold > 0)
          (Icons.speed_rounded, '${plainNumber(hold)}× speed', ['Hold']),
        (Icons.visibility_rounded, 'Controls', [touch ? 'Tap' : 'Move']),
      ]),
      section(Icons.menu_book_rounded, 'Gestures in the reader', [
        (Icons.tune_rounded, 'Controls', ['Tap the middle']),
        if (on(Settings.tapToTurn))
          (Icons.auto_stories_rounded, 'Turn pages', ['Tap a side']),
        if (on(Settings.doubleTapZoom))
          (Icons.zoom_in_rounded, 'Zoom in and out', ['Double tap']),
        if (touch) (Icons.pinch_rounded, 'Any size', ['Two fingers']),
        if (ref.setting(Settings.holdPage) case final does
            when does != HoldPage.nothing)
          (Icons.front_hand_rounded, '${does.label}, this page', ['Hold']),
      ]),
    ];
    return SettingsPart(
      touch ? [...gestures, ...keys] : [...keys, ...gestures],
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.row);

  final _Row row;

  @override
  Widget build(BuildContext context) {
    final (icon, does, keys) = row;
    return ControlRow(
      title: does,
      icon: icon,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (final key in keys) _Key(key)],
      ),
    );
  }
}

/// A key as it is on a keyboard, or the words for a gesture.
class _Key extends StatelessWidget {
  const _Key(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 32),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: context.corner(10),
        boxShadow: [
          BoxShadow(color: colors.outline, offset: const Offset(0, 2)),
        ],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge,
      ),
    );
  }
}
