import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../core/backup/kept_backups.dart';
import '../core/cache/caches.dart';
import '../core/downloads/download_notifier.dart';
import '../core/downloads/downloads.dart';
import '../core/haptics.dart';
import '../core/library_repository.dart';
import '../core/net/offline.dart';
import '../core/preferences/preferences.dart';
import '../core/releases/notifications.dart';
import '../core/releases/releases.dart';
import '../core/tracking/accounts.dart';
import '../core/tracking/catalogue_providers.dart';
import '../core/tracking/device_list.dart';
import '../core/tracking/favourites.dart';
import '../core/tracking/finished_titles.dart';
import '../core/tracking/links.dart';
import '../core/tracking/list_transfer.dart';
import '../core/tracking/my_list.dart';
import '../core/tracking/other_lists.dart';
import '../core/tracking/progress_sync.dart';
import '../core/tracking/sign_in_return.dart';
import '../core/updates/updates.dart';
import '../core/widgets/back_to_top.dart';
import '../core/widgets/floating_sheet.dart';
import '../core/widgets/message_view.dart';
import '../core/widgets/motion.dart';
import '../features/cast/tv_bar.dart';
import '../features/extensions/extension_providers.dart';
import '../features/extensions/extension_updates.dart';
import '../features/media/rate_finished.dart';
import '../features/news/new_units_page.dart';
import '../features/settings/settings_news.dart';
import '../features/settings/transfer_sheet.dart';
import '../features/updates/update_sheet.dart';
import 'dock.dart';
import 'router.dart';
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

  /// Not at once: there is enough to do when the app opens.
  void _trim() {
    _trimming?.cancel();
    _trimming = Timer(const Duration(seconds: 20), () {
      ref
          .read(cachesProvider)
          .trim()
          .catchError(
            (Object error) => debugPrint('Caches were not trimmed: $error'),
          );
    });
  }

  void _syncFavourites() => ref
      .read(favouriteSyncProvider)
      .pull()
      .catchError(
        (Object error) => debugPrint('Favourites were not asked for: $error'),
      );

  Timer? _trimming;

  void _resumed() {
    _trim();
    ref.read(progressSyncProvider).send().ignore();
    _syncFavourites();
    ref.read(keptBackupsProvider.notifier).makeIfDue().ignore();
    ref.read(releasesProvider.notifier).resumed().ignore();
    announceUpdates(context, ref).ignore();
    announceExtensionUpdates(context, ref);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resumed);
    HardwareKeyboard.instance.addHandler(_secret);
    _router = ref.read(routerProvider);
    _router.routerDelegate
      ..addListener(_question)
      ..addListener(_untuck);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resumed();
      final notifications = ref.read(notificationsProvider);
      if (notifications is SystemNotifications) {
        notifications.open((payload) {
          if (!mounted) return;
          context.push(notificationRoute(payload)).ignore();
          if (payload == installPayload) {
            ref.read(installProvider.notifier).install().ignore();
          }
        }).ignore();
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _trimming?.cancel();
    _router.routerDelegate
      ..removeListener(_question)
      ..removeListener(_untuck);
    HardwareKeyboard.instance.removeHandler(_secret);
    super.dispose();
  }

  late final GoRouter _router;

  /// Another page may be too short to bring the dock back by scrolling.
  void _untuck() {
    if (!_tucked) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _tucked = false);
    });
  }

  var _asking = false;

  /// Asks whether to keep the lists up to date with a title, but not on top of
  /// what somebody is reading or watching.
  void _question() {
    if (_asking ||
        ref.read(updateQuestionProvider) == null &&
            ref.read(finishedTitleProvider) == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _asking) return;
      final matches = _router.routerDelegate.currentConfiguration.matches;
      final at = matches.lastOrNull?.matchedLocation ?? '';
      if (at.startsWith('/read') || at.startsWith('/watch')) return;
      final question = ref.read(updateQuestionProvider.notifier).take();
      _asking = true;
      try {
        if (question == null) {
          final title = ref.read(finishedTitleProvider.notifier).take();
          if (title != null) await showRateFinished(context, ref, title);
          return;
        }
        final update = await askAboutUpdates(context, ref, question);
        if (update == null || !mounted) return;
        final sync = ref.read(progressSyncProvider);
        await sync.answer(question, update: update);
      } finally {
        _asking = false;
      }
    });
  }

  /// Something for people with a keyboard.
  final _typed = <LogicalKeyboardKey>[];
  static const _code = [
    ...[LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowUp],
    ...[LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowDown],
    ...[LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight],
    ...[LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight],
    ...[LogicalKeyboardKey.keyB, LogicalKeyboardKey.keyA],
  ];

  /// With Ctrl, or the command key of a Mac. See `shortcut_list.dart`.
  bool _shortcut(LogicalKeyboardKey key) {
    final keyboard = HardwareKeyboard.instance;
    final held = Platform.isMacOS
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    if (!held || keyboard.isAltPressed || keyboard.isShiftPressed) return false;
    final matches = _router.routerDelegate.currentConfiguration.matches;
    final at = matches.lastOrNull?.matchedLocation ?? '';
    // These have keys of their own, and nobody wants to lose their place.
    if (at.startsWith('/read') || at.startsWith('/watch')) return false;
    final page = const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ].indexOf(key);
    if (page >= 0) {
      _router.go(_pages[page].location);
    } else if (key == LogicalKeyboardKey.comma) {
      _router.go(Routes.settings);
    } else if (key == LogicalKeyboardKey.keyK) {
      if (!at.startsWith(Routes.search())) {
        _router.push(Routes.search()).ignore();
      }
    } else {
      return false;
    }
    return true;
  }

  bool _secret(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (_shortcut(event.logicalKey)) return true;
    _typed.add(event.logicalKey);
    if (_typed.length > _code.length) _typed.removeAt(0);
    if (listEquals(_typed, _code)) {
      _typed.clear();
      _router.push(Routes.sky).ignore();
    }
    return false;
  }

  /// On phones the dock makes room while the person scrolls down a page.
  bool _onScroll(UserScrollNotification scroll) {
    if (scroll.metrics.axis != Axis.vertical) return false;
    if (scroll.context case final list?) {
      if (Scrollable.maybeOf(list) case final list?) {
        _lists[widget.shell.currentIndex] = list;
      }
    }
    final tucked = switch (scroll.direction) {
      ScrollDirection.reverse =>
        !isWide(context) &&
            ref.read(preferencesProvider).get(Settings.dockHides),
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
    Haptics.choose();
    setState(() => _tucked = false);
    if (index != widget.shell.currentIndex) {
      _arrivedAt = DateTime.now();
      widget.shell.goBranch(index);
      return;
    }
    // Choosing the current one again goes back step by step: to its first
    // screen, to the top of that, and then it does something of its own.
    final at = _router.routerDelegate.currentConfiguration.uri.path;
    if (at != _pages[index].location) {
      widget.shell.goBranch(index, initialLocation: true);
      return;
    }
    if (_lists[index] case final list?
        when list.mounted && list.position.pixels > 8) {
      goToTop(context, list.position);
      return;
    }
    final arrived = _arrivedAt;
    // Two quick taps are only somebody in a hurry to get here.
    final hurried =
        arrived != null &&
        DateTime.now().difference(arrived) < const Duration(milliseconds: 700);
    if (hurried || !ref.read(preferencesProvider).get(Settings.dockAgain)) {
      return;
    }
    _pages[index].again();
  }

  DateTime? _arrivedAt;

  /// What was scrolled last on each of the main screens.
  final _lists = <int, ScrollableState>{};

  /// The main screens, in the same order as the branches in `router.dart`, and
  /// what their button does when there is nowhere left to go back to.
  late final _pages = <({String location, String words, VoidCallback again})>[
    (
      location: Routes.home,
      words: 'switch between anime and manga',
      again: () {
        final type = ref.read(preferencesProvider).get(Settings.mediaType);
        ref
            .change(
              Settings.mediaType,
              MediaType.values.firstWhere((other) => other != type),
            )
            .ignore();
      },
    ),
    (
      location: Routes.discover,
      words: 'search',
      again: () => context.push(Routes.search()).ignore(),
    ),
    (
      location: Routes.history,
      words: 'go on with the last title',
      again: _resumeLast,
    ),
    (
      location: Routes.extensions,
      words: 'look in all extensions',
      again: () => context.push(Routes.findInside()).ignore(),
    ),
    (
      location: Routes.settings,
      words: 'switch incognito mode',
      again: () {
        final on = !ref.read(preferencesProvider).get(Settings.incognito);
        // The bar at the top shows it.
        ref.change(Settings.incognito, on).ignore();
      },
    ),
  ];

  /// Opens what is at the top of the history where it was left.
  void _resumeLast() {
    final last = ref.read(historyProvider).value?.firstOrNull;
    if (last == null) {
      showMessage(context, 'Nothing opened yet');
      return;
    }
    final HistoryItem(:title, :progress, :catalogId) = last;
    context
        .push(
          !progress.completed
              ? Routes.unit(title.key, progress.unitId)
              // What comes next is on its page.
              : catalogId == null
              ? Routes.title(title.key)
              : Routes.media(title.type, catalogId),
        )
        .ignore();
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

  /// Asks for what could not be had without a connection.
  void _online() {
    ref.read(progressSyncProvider).send().ignore();
    _syncFavourites();
    for (final type in MediaType.values) {
      if (ref.read(myListProvider(type)).hasError) {
        ref.invalidate(myListProvider(type));
      }
      // Does nothing while nobody shows them.
      ref.invalidate(shelvesProvider(type), asReload: true);
    }
  }

  /// Greets somebody who has just connected, however they did it.
  void _greet(
    Tracker tracker,
    AsyncValue<SignIn?>? before,
    AsyncValue<SignIn?> now,
  ) {
    final name = now.value?.account.name;
    if (name != null && (before?.hasValue ?? false) && before!.value == null) {
      showMessage(context, 'Welcome, $name');
      _takeAlong(tracker).ignore();
    }
  }

  /// Offers to bring the list from before the account to [tracker].
  Future<void> _takeAlong(Tracker tracker) async {
    final device = ref.read(deviceListProvider);
    if (await device.isEmpty) return;
    final transfer = ref.read(listTransferProvider.notifier);
    final TransferPlan plan;
    try {
      plan = await transfer.planCopy(device, tracker);
    } on TrackerException catch (error) {
      // It can still be done in the settings.
      debugPrint('The list of this device was not compared: $error');
      return;
    }
    final count = plan.items.length;
    if (count == 0 || !mounted) return;
    final titles = count == 1 ? '1 title' : '$count titles';
    if (!await confirm(
          context,
          title: 'Take your list along?',
          message:
              '$titles from this device can go to ${tracker.name}. You can '
              'also do that later in the settings, under Tracking.',
          action: 'Choose titles',
          icon: Icons.move_down_rounded,
        ) ||
        !mounted) {
      return;
    }
    final chosen = await chooseTransfer(context, plan);
    if (chosen == null) return;
    await transfer.run(chosen);
    if (!mounted) return;
    final ended = ref.read(listTransferProvider);
    showMessage(
      context,
      ended?.problem ?? 'Your list is at ${tracker.name} as well',
    );
  }

  @override
  Widget build(BuildContext context) {
    for (final tracker in ref.watch(trackersProvider)) {
      ref.listen(
        signInProvider(tracker.id),
        (before, now) => _greet(tracker, before, now),
      );
    }
    ref
      ..listen(favouriteKeeperProvider, (before, now) {
        if (before == null && now != null) _syncFavourites();
      })
      ..listen(updateQuestionProvider, (_, _) => _question())
      ..listen(finishedTitleProvider, (_, _) => _question())
      ..listen(offlineProvider, (before, now) {
        if ((before?.isOn ?? false) && !now.isOn) _online();
      })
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
    final news = ref.watch(settingsNewsProvider);
    final dockScale = ref.setting(Settings.dockSize).scale;
    final counts = ref.setting(Settings.dockCounts);
    final media = MediaQuery.of(context);
    final typing = media.viewInsets.bottom > 0;
    String? again(int page) =>
        ref.setting(Settings.dockAgain) ? _pages[page].words : null;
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
                  bottom:
                      media.padding.bottom + Dock.height * dockScale + _margin,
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
                      const TvBar(),
                      Dock(
                        index: widget.shell.currentIndex,
                        onSelected: _select,
                        showsLabel: ref.setting(Settings.dockLabel),
                        scale: dockScale,
                        // In the same order as [_pages].
                        items: [
                          DockItem(
                            'Home',
                            Icons.home_outlined,
                            Icons.home_rounded,
                            again: again(0),
                          ),
                          DockItem(
                            'Discover',
                            Icons.explore_outlined,
                            Icons.explore_rounded,
                            again: again(1),
                          ),
                          DockItem(
                            'History',
                            Icons.history_rounded,
                            Icons.history_rounded,
                            again: again(2),
                          ),
                          DockItem(
                            'Extensions',
                            Icons.extension_outlined,
                            Icons.extension_rounded,
                            badge: counts ? updates : 0,
                            again: again(3),
                          ),
                          DockItem(
                            'Settings',
                            Icons.tune_rounded,
                            Icons.tune_rounded,
                            badge: counts ? news.count : 0,
                            busy: counts && news.busy,
                            progress: news.progress,
                            note: counts ? news.words : null,
                            again: again(4),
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

/// Somebody's answer to whether their lists should follow a title. Null when
/// they gave none.
Future<bool?> askAboutUpdates(
  BuildContext context,
  WidgetRef ref,
  UpdateQuestion question,
) async {
  final link = question.link;
  final title = await ref
      .read(libraryRepositoryProvider)
      .watchTitle(link.key)
      .first;
  if (!context.mounted) return null;
  final manga = link.type == MediaType.manga;
  return showFloatingSheet<bool>(
    context,
    title: 'Keep your list up to date?',
    subtitle: title?.name,
    icon: Icons.sync_rounded,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            'You finished ${manga ? 'chapter' : 'episode'} '
            '${question.progress}. Your answer counts for the next ones as '
            'well.',
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, for this title'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No, never for this one'),
          ),
        ],
      ),
    ),
  );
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
      _controller.duration = Motion.standard;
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
