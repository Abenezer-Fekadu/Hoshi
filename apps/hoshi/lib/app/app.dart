import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/log/app_log.dart';
import '../core/net/names.dart';
import '../core/preferences/preferences.dart';
import '../features/privacy/lock_gate.dart';
import 'router.dart';
import 'theme.dart';

class HoshiApp extends ConsumerWidget {
  const HoshiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..listen(preferencesProvider.select((p) => p.get(Settings.keepLog)), (
        _,
        keep,
      ) {
        AppLog.instance.keep = keep;
      })
      ..listen(preferencesProvider.select((p) => p.get(Settings.logRequests)), (
        _,
        on,
      ) {
        AppLog.instance.requests = on;
      })
      ..listen(preferencesProvider.select((p) => p.get(Settings.nameLookup)), (
        _,
        mode,
      ) {
        SiteNames.instance.mode = mode;
      });
    final (mode, look, accent, black, still) = ref.watch(
      preferencesProvider.select(
        (p) => (
          p.get(Settings.theme),
          p.get(Settings.look),
          p.get(Settings.accent),
          p.get(Settings.pureBlack),
          p.get(Settings.reduceMotion),
        ),
      ),
    );
    return MaterialApp.router(
      title: 'Hoshi',
      showPerformanceOverlay: ref.setting(Settings.performanceOverlay),
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, accent, look: look),
      darkTheme: buildTheme(
        Brightness.dark,
        accent,
        look: look,
        pureBlack: black,
      ),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: still ? true : null),
        child: LockGate(child: child!),
      ),
      scrollBehavior: const _ScrollBehavior(),
    );
  }
}

/// Lets a mouse drag shelves and pages, as a finger would.
class _ScrollBehavior extends MaterialScrollBehavior {
  const _ScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
