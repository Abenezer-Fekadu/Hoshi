import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/preferences/preferences.dart';
import '../core/widgets/motion.dart';
import 'router.dart';

/// Says above every page that incognito mode is on, and ends it with a tap.
/// Not in the player and the reader, which need all of the screen.
class IncognitoBar extends ConsumerStatefulWidget {
  const IncognitoBar({super.key, required this.child});

  static const _height = 30.0;

  final Widget child;

  @override
  ConsumerState<IncognitoBar> createState() => _IncognitoBarState();
}

class _IncognitoBarState extends ConsumerState<IncognitoBar> {
  late final GoRouter _router;

  /// Whether the player or the reader is open.
  var _isFull = false;

  @override
  void initState() {
    super.initState();
    _router = ref.read(routerProvider);
    _router.routerDelegate.addListener(_moved);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_moved);
    super.dispose();
  }

  // The router says so while it builds, when nothing else may change yet.
  void _moved() => scheduleMicrotask(() {
    if (!mounted) return;
    final last = _router.routerDelegate.currentConfiguration.lastOrNull;
    final isFull = const {'/watch', '/read'}.contains(last?.matchedLocation);
    if (isFull != _isFull) setState(() => _isFull = isFull);
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final shown = ref.setting(Settings.incognito) && !_isFull;
    return TweenAnimationBuilder(
      tween: Tween(end: shown ? 1.0 : 0.0),
      duration: Motion.of(context, Motion.glide),
      curve: Motion.settle,
      child: widget.child,
      builder: (context, open, child) {
        final top = media.padding.top;
        EdgeInsets below(EdgeInsets edges) =>
            edges.copyWith(top: edges.top * (1 - open));
        return Column(
          children: [
            SizedBox(
              height: (top + IncognitoBar._height) * open,
              width: double.infinity,
              child: open == 0
                  ? null
                  : ClipRect(child: _bar(context, ref, top)),
            ),
            Expanded(
              // The bar is already below the clock and the battery.
              child: MediaQuery(
                data: media.copyWith(
                  padding: below(media.padding),
                  viewPadding: below(media.viewPadding),
                ),
                child: child!,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _bar(BuildContext context, WidgetRef ref, double top) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final style = theme.textTheme.labelLarge?.copyWith(color: color);
    void end() => ref.change(Settings.incognito, false).ignore();
    return OverflowBox(
      alignment: Alignment.bottomCenter,
      minHeight: top + IncognitoBar._height,
      maxHeight: top + IncognitoBar._height,
      child: Material(
        color: theme.colorScheme.primaryContainer,
        child: Semantics(
          button: true,
          label: 'Incognito mode is on. Turn it off',
          excludeSemantics: true,
          onTap: end,
          child: InkWell(
            onTap: end,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, top, 16, 0),
              // There is no room for more than a line, however large.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Row(
                  spacing: 8,
                  children: [
                    Icon(Icons.visibility_off_rounded, size: 17, color: color),
                    Expanded(
                      child: Text(
                        'Incognito mode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                    Text('Turn off', style: style),
                    Icon(Icons.close_rounded, size: 17, color: color),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
