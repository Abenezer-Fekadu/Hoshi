import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/backup/kept_backups.dart';
import '../core/downloads/download_notifier.dart';
import '../core/downloads/downloads.dart';
import '../core/preferences/preferences.dart';
import '../core/releases/notifications.dart';
import '../core/releases/releases.dart';
import '../core/tracking/accounts.dart';
import '../core/tracking/other_lists.dart';
import '../core/tracking/progress_sync.dart';
import '../core/tracking/sign_in_return.dart';
import '../core/updates/updates.dart';
import '../core/widgets/message_view.dart';
import '../core/widgets/motion.dart';
import '../features/cast/tv_bar.dart';
import '../features/extensions/extension_providers.dart';
import '../features/extensions/extension_updates.dart';
import '../features/news/new_units_page.dart';
import '../features/updates/update_sheet.dart';
import 'dock.dart';
import 'theme.dart';

/// The frame around the main screens: the page, and the dock floating over it.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _margin = 14.0;

  /// How long a second press of the back button closes the app.
  static const _leaveWithin = Duration(seconds: 2);

  var _tucked = false;
  DateTime? _backAt;

  /// Coming back to the app is often coming back to a connection.
  late final AppLifecycleListener _lifecycle;

  void _resumed() {
    ref.read(progressSyncProvider).send().ignore();
    ref.read(keptBackupsProvider.notifier).makeIfDue().ignore();
    ref.read(releasesProvider.notifier).resumed().ignore();
    announceUpdates(context, ref).ignore();
    announceExtensionUpdates(context, ref);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resumed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resumed();
      final notifications = ref.read(notificationsProvider);
      if (notifications is SystemNotifications) {
        notifications.open((payload) {
          if (mounted) {
            context.push(notificationRoute(payload)).ignore();
          }
        }).ignore();
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// On phones the dock makes room while the person scrolls down a page.
  bool _onScroll(UserScrollNotification scroll) {
    if (scroll.metrics.axis != Axis.vertical) return false;
    final tucked = switch (scroll.direction) {
      ScrollDirection.reverse => !isWide(context),
      ScrollDirection.forward => false,
      ScrollDirection.idle => _tucked,
    };
    if (tucked != _tucked) setState(() => _tucked = tucked);
    return false;
  }

  /// Brings the dock back when a page became too short to scroll.
  bool _onMetrics(ScrollMetricsNotification change) {
    final metrics = change.metrics;
    if (_tucked &&
        metrics.axis == Axis.vertical &&
        metrics.maxScrollExtent <= metrics.minScrollExtent) {
      setState(() => _tucked = false);
    }
    return false;
  }

  void _select(int index) {
    HapticFeedback.selectionClick().ignore();
    setState(() => _tucked = false);
    // Choosing the current tab again returns to its first screen.
    widget.shell.goBranch(
      index,
      initialLocation: index == widget.shell.currentIndex,
    );
  }

  /// The back button goes home first, and closes the app only when it is
  /// pressed twice there. Pages on top of this one have gone before.
  void _back() {
    if (widget.shell.currentIndex != 0) {
      _select(0);
      return;
    }
    final now = DateTime.now();
    final last = _backAt;
    if (last != null && now.difference(last) < _leaveWithin) {
      SystemNavigator.pop().ignore();
      return;
    }
    _backAt = now;
    showMessage(context, 'Press back again to exit', duration: _leaveWithin);
  }

  /// Greets somebody who has just connected, however they did it.
  void _greet(AsyncValue<SignIn?>? before, AsyncValue<SignIn?> now) {
    final name = now.value?.account.name;
    if (name != null && (before?.hasValue ?? false) && before!.value == null) {
      showMessage(context, 'Welcome, $name');
    }
  }

  @override
  Widget build(BuildContext context) {
    for (final tracker in ref.watch(trackersProvider)) {
      ref.listen(signInProvider(tracker.id), _greet);
    }
    ref
      ..listen(trackingNoticeProvider, (_, notice) {
        if (notice != null) showMessage(context, notice.text);
      })
      ..listen(newUpdatesProvider, (_, _) {
        announceExtensionUpdates(context, ref);
      })
      ..listen(signInReturnProvider, (_, now) {
        if (now case AsyncError(:final error)) {
          showMessage(context, errorMessage(error));
        }
      })
      ..watch(releasesProvider.select((_) => null))
      ..watch(downloadResumerProvider)
      ..watch(downloadNotifierProvider)
      ..watch(extensionUpdaterProvider);
    final updates = ref.watch(newUpdatesProvider).length;
    final media = MediaQuery.of(context);
    final typing = media.viewInsets.bottom > 0;
    final hidden = typing || (_tucked && !media.accessibleNavigation);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => _back(),
      child: Scaffold(
        body: Stack(
          children: [
            MediaQuery(
              // Pages see the dock as part of the screen's own edge.
              data: media.copyWith(
                padding: media.padding.copyWith(
                  bottom: media.padding.bottom + Dock.height + _margin,
                ),
              ),
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: _onMetrics,
                child: NotificationListener<UserScrollNotification>(
                  onNotification: _onScroll,
                  child: widget.shell,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  _margin,
                  0,
                  _margin,
                  media.padding.bottom + _margin,
                ),
                child: AnimatedSlide(
                  offset: Offset(0, hidden ? 2 : 0),
                  duration: Motion.of(context, Motion.glide),
                  curve: hidden ? Curves.easeInOutCubic : Motion.spring,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      if (ref.setting(Settings.incognito))
                        const _IncognitoPill(),
                      const TvBar(),
                      Dock(
                        index: widget.shell.currentIndex,
                        onSelected: _select,
                        // In the same order as the branches in `router.dart`.
                        items: [
                          const DockItem(
                            'Home',
                            Icons.home_outlined,
                            Icons.home_rounded,
                          ),
                          const DockItem(
                            'Discover',
                            Icons.explore_outlined,
                            Icons.explore_rounded,
                          ),
                          const DockItem(
                            'History',
                            Icons.history_rounded,
                            Icons.history_rounded,
                          ),
                          DockItem(
                            'Extensions',
                            Icons.extension_outlined,
                            Icons.extension_rounded,
                            badge: updates,
                          ),
                          DockItem(
                            'Settings',
                            Icons.tune_rounded,
                            Icons.tune_rounded,
                            badge: ref.watch(newReleaseProvider) == null
                                ? 0
                                : 1,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A reminder that nothing is being remembered. Tapping it ends that.
class _IncognitoPill extends ConsumerWidget {
  const _IncognitoPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return Entrance(
      child: Pressable(
        label: 'Incognito mode is on. Turn it off',
        radius: 17,
        onTap: () {
          ref.change(Settings.incognito, false);
          showMessage(context, 'Incognito mode is off');
        },
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: colors.inverseSurface,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Icon(
                Icons.visibility_off_rounded,
                size: 16,
                color: colors.onInverseSurface,
              ),
              Text(
                'Incognito',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: colors.onInverseSurface),
              ),
              Icon(
                Icons.close_rounded,
                size: 16,
                color: colors.onInverseSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Holds the main screens and slides between them, in the direction of the
/// dock. All of them stay alive, so each keeps its place.
class BranchSwitcher extends StatefulWidget {
  const BranchSwitcher({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<BranchSwitcher> createState() => _BranchSwitcherState();
}

class _BranchSwitcherState extends State<BranchSwitcher>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.standard,
    value: 1,
  );
  late final _arrive = CurvedAnimation(
    parent: _controller,
    curve: Motion.settle,
  );

  /// Gone before the arriving screen is halfway.
  late final _leave = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, .4, curve: Curves.easeOut),
  );
  var _direction = 1.0;
  int? _leaving;

  @override
  void didUpdateWidget(BranchSwitcher old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _direction = widget.index > old.index ? 1 : -1;
    _leaving = old.index;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      _leaving = null;
    } else {
      _controller.forward(from: 0).then((_) {
        if (mounted) setState(() => _leaving = null);
      });
    }
  }

  @override
  void dispose() {
    _arrive.dispose();
    _leave.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final (i, child) in widget.children.indexed)
        _branch(
          child,
          active: i == widget.index,
          leaving: i == _leaving && i != widget.index,
        ),
    ],
  );

  Widget _branch(Widget child, {required bool active, required bool leaving}) =>
      Offstage(
        offstage: !active && !leaving,
        child: TickerMode(
          enabled: active || leaving,
          child: HeroMode(
            // A cover can be on several screens; only the visible one may fly.
            enabled: active,
            child: ExcludeFocus(
              excluding: !active,
              child: IgnorePointer(
                ignoring: !active,
                child: FadeTransition(
                  opacity: active ? _arrive : ReverseAnimation(_leave),
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(active ? .08 * _direction : 0, 0),
                      end: Offset(active ? 0 : -.08 * _direction, 0),
                    ).animate(_arrive),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
