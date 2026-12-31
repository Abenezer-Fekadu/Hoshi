import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/preferences/preferences.dart';
import '../core/widgets/motion.dart';
import 'router.dart';

/// Says above every page that incognito mode is on, and ends it with a tap.
/// The player and the reader need all of the screen, so there it only shows for
/// a moment. That includes extensions that are always incognito.
class IncognitoBar extends ConsumerStatefulWidget {
  const IncognitoBar({super.key, required this.child});

  static const _height = 30.0;

  final Widget child;

  @override
  ConsumerState<IncognitoBar> createState() => _IncognitoBarState();
}

class _IncognitoBarState extends ConsumerState<IncognitoBar> {
  late final GoRouter _router;

  /// Where the player or the reader is, or null on other pages.
  Uri? _at;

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
    final at = _place(_router);
    if (at != _at) setState(() => _at = at);
  });

  @override
  Widget build(BuildContext context) {
    final at = _at;
    final on = ref.setting(Settings.incognito);
    final source = at?.queryParameters['source'];
    final hidden =
        on ||
        source != null &&
            ref.watch(preferencesProvider.select((p) => p.isPrivate(source)));
    return Stack(
      children: [
        _withBar(context, ref, shown: on && at == null, child: widget.child),
        if (at != null && hidden)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              // Below the bar of the player and the reader.
              minimum: const EdgeInsets.only(top: 76),
              child: _Note(key: ValueKey(at.path)),
            ),
          ),
      ],
    );
  }

  static Uri? _place(GoRouter router) {
    final last = router.routerDelegate.currentConfiguration.lastOrNull;
    if (last == null) return null;
    final path = last.matchedLocation;
    if (path != '/watch' && path != '/read') return null;
    return switch (last) {
      ImperativeRouteMatch(:final matches) => matches.uri,
      _ => router.routerDelegate.currentConfiguration.uri,
    };
  }

  Widget _withBar(
    BuildContext context,
    WidgetRef ref, {
    required bool shown,
    required Widget child,
  }) {
    final media = MediaQuery.of(context);
    return TweenAnimationBuilder(
      tween: Tween(end: shown ? 1.0 : 0.0),
      duration: Motion.of(context, Motion.glide),
      curve: Motion.settle,
      child: child,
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

/// Comes for a moment when something is opened that leaves no trace.
class _Note extends StatefulWidget {
  const _Note({super.key});

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  var _shown = true;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      const Duration(seconds: 4),
      () => setState(() => _shown = false),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: Motion.of(context, Motion.glide),
        child: Center(
          child: Entrance(
            child: Material(
              color: theme.colorScheme.primaryContainer,
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Icon(Icons.visibility_off_rounded, size: 18, color: color),
                    Text(
                      'Incognito. This leaves no trace',
                      style: theme.textTheme.labelLarge?.copyWith(color: color),
                    ),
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
