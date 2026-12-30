import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show RemoteFile;

import 'floating.dart';
import 'motion.dart';
import 'remote_image.dart';

/// Opens a panel that floats up from the bottom, like the dock.
///
/// It wears the colours of [cover] when it is about one title, and otherwise
/// those of the theme around an [icon]. [barrierColor] is for what lies
/// behind it, where that has to stay in view.
Future<T?> showFloatingSheet<T>(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Widget Function(BuildContext context) builder,
  String? subtitle,
  RemoteFile? cover,
  Color? barrierColor,
}) {
  final colors = Theme.of(context).colorScheme;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor:
        barrierColor ??
        Color.lerp(Colors.black, colors.primary, .14)!.withValues(alpha: .6),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 420),
      reverseDuration: Duration(milliseconds: 200),
      // Rises a little too far. There is room for that below the panel.
      curve: Cubic(.2, 1.12, .4, 1),
    ),
    builder: (context) => _AboveKeyboard(
      child: FloatingPanel(
        radius: 30,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 220,
              child: _Glow(cover),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(title, icon, subtitle, cover),
                Flexible(child: Entrance(index: 3, child: builder(context))),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Keeps [child] above the keyboard. On its own, so that the inside of a sheet
/// is not built again for each step of the keyboard.
class _AboveKeyboard extends StatelessWidget {
  const _AboveKeyboard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      14,
      14,
      14,
      14 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: child,
  );
}

/// Colour that falls from the top edge.
class _Glow extends StatelessWidget {
  const _Glow(this.cover);

  final RemoteFile? cover;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: cover == null
        ? DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-.75, -1),
                // Of the height, so that it has faded before the lower edge.
                radius: 1,
                colors: [
                  Theme.of(context).colorScheme.primary.withValues(alpha: .26),
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0),
                ],
              ),
            ),
          )
        : PageWash(cover: cover, height: 220),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.title, this.icon, this.subtitle, this.cover);

  final String title;
  final IconData icon;
  final String? subtitle;
  final RemoteFile? cover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12, right: 8),
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: .22),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            children: [
              _Arriving(
                child: cover == null
                    ? SheetBadge(icon)
                    : SizedBox(
                        width: 48,
                        child: CoverImage(
                          cover: cover,
                          title: title,
                          radius: 14,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Entrance(
                  index: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge,
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The star that stands for Hoshi, around an icon.
class SheetBadge extends StatelessWidget {
  const SheetBadge(this.icon, {super.key, this.size = 52, this.color});

  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: color ?? colors.primary,
        shape: const StarBorder(
          points: 8,
          innerRadiusRatio: .82,
          pointRounding: .5,
          valleyRounding: .5,
        ),
      ),
      child: Icon(
        icon,
        size: size * .46,
        color: color == null ? colors.onPrimary : colors.onError,
      ),
    );
  }
}

/// Springs up with a small turn, just after the panel around it.
class _Arriving extends StatelessWidget {
  const _Arriving({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Motion.of(context, const Duration(milliseconds: 620)),
    curve: const Interval(.2, 1, curve: Cubic(.2, 1.7, .4, 1)),
    builder: (context, t, child) => Transform.rotate(
      angle: (1 - t) * -.9,
      child: Transform.scale(scale: .4 + .6 * t, child: child),
    ),
    child: child,
  );
}

/// Asks before something that matters. [danger] is for what is lost for good.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  IconData icon = Icons.help_outline_rounded,
  bool danger = false,
}) async =>
    await showFloatingSheet<bool>(
      context,
      title: title,
      icon: icon,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return SheetBody(
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
          child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
        );
      },
    ) ??
    false;

/// The usual inside of a floating sheet: something to scroll, and below it
/// buttons of the same width that stay in view.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.child, this.actions = const []});

  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
          child: child,
        ),
      ),
      if (actions.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Row(
            spacing: 10,
            children: [for (final action in actions) Expanded(child: action)],
          ),
        ),
    ],
  );
}
