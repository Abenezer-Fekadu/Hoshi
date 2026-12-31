import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/net/offline.dart';
import '../core/preferences/preferences.dart';
import '../core/widgets/motion.dart';
import 'router.dart';

/// Says above every page that Hoshi is incognito or offline, and ends that
/// with a tap. Not in the player and the reader, which need all of the screen.
class ModeBar extends ConsumerStatefulWidget {
  const ModeBar({super.key, required this.child});

  static const _height = 30.0;

  final Widget child;

  @override
  ConsumerState<ModeBar> createState() => _ModeBarState();
}

class _ModeBarState extends ConsumerState<ModeBar> {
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
    final modes = _modes(ref);
    // What it said last, while it closes.
    if (modes.isNotEmpty) _last = modes;
    final shown = modes.isNotEmpty && !_isFull;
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
              height: (top + ModeBar._height) * open,
              width: double.infinity,
              child: open == 0 ? null : ClipRect(child: _bar(context, top)),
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

  var _last = const <_Mode>[];

  static List<_Mode> _modes(WidgetRef ref) {
    final offline = ref.watch(offlineProvider);
    return [
      if (ref.setting(Settings.incognito))
        (
          icon: Icons.visibility_off_rounded,
          name: 'Incognito mode',
          short: 'Incognito',
          end: () => ref.change(Settings.incognito, false).ignore(),
        ),
      if (offline.isOn)
        (
          icon: Icons.cloud_off_rounded,
          name: offline == Offline.chosen ? 'Offline mode' : 'No connection',
          short: offline == Offline.chosen ? 'Offline' : 'No connection',
          end: offline == Offline.chosen
              ? () => ref.change(Settings.offline, false).ignore()
              // It ends by itself.
              : null,
        ),
    ];
  }

  Widget _bar(BuildContext context, double top) {
    final colors = Theme.of(context).colorScheme;
    return OverflowBox(
      alignment: Alignment.bottomCenter,
      minHeight: top + ModeBar._height,
      maxHeight: top + ModeBar._height,
      child: Material(
        color: colors.primaryContainer,
        // There is no room for more than a line, however large.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, mode) in _last.indexed) ...[
                if (index > 0)
                  Padding(
                    padding: EdgeInsets.only(top: top + 7, bottom: 7),
                    child: VerticalDivider(
                      width: 1,
                      color: colors.onPrimaryContainer.withValues(alpha: .4),
                    ),
                  ),
                Expanded(child: _part(context, mode, top)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _part(BuildContext context, _Mode mode, double top) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final style = theme.textTheme.labelLarge?.copyWith(color: color);
    final alone = _last.length == 1;
    final end = mode.end;
    return Semantics(
      button: end != null,
      label: end == null
          ? 'There is no connection'
          : '${mode.name} is on. Turn it off',
      excludeSemantics: true,
      onTap: end,
      child: InkWell(
        onTap: end,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top, 16, 0),
          child: Row(
            spacing: 8,
            children: [
              Icon(mode.icon, size: 17, color: color),
              Expanded(
                child: Text(
                  alone ? mode.name : mode.short,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
              if (end != null) ...[
                if (alone) Text('Turn off', style: style),
                Icon(Icons.close_rounded, size: 17, color: color),
              ] else if (alone)
                Text('Only what is on this device', style: style),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something that is different from usual. Without [end], it ends by itself.
typedef _Mode = ({
  IconData icon,
  String name,

  /// For when there is another one beside it.
  String short,
  VoidCallback? end,
});
