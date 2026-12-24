import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/preferences/preferences.dart';
import 'router.dart';
import 'theme.dart';

class HoshiApp extends ConsumerWidget {
  const HoshiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (mode, accent) = ref.watch(
      preferencesProvider.select((p) => (p.themeMode, p.accent)),
    );
    return MaterialApp.router(
      title: 'Hoshi',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, accent),
      darkTheme: buildTheme(Brightness.dark, accent),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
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
