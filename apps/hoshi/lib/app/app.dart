import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/haptics.dart';
import '../core/log/app_log.dart';
import '../core/net/data_saver.dart';
import '../core/net/names.dart';
import '../core/preferences/preferences.dart';
import '../core/widgets/motion.dart';
import '../features/privacy/lock_gate.dart';
import 'card_style.dart';
import 'mode_bar.dart';
import 'router.dart';
import 'theme.dart';

/// How the person wants cards and effects.
CardStyle cardStyleOf(WidgetRef ref) => ref.watch(
  preferencesProvider.select(
    (p) => CardStyle(
      poster: p.get(Settings.posterStyle),
      shape: p.get(Settings.posterShape),
      outline: p.get(Settings.posterOutline),
      shadow: p.get(Settings.posterShadow),
      badgeLook: p.get(Settings.badgeLook),
      titles: p.get(Settings.posterTitle),
      badgePlace: p.get(Settings.badgePlace),
      bars: p.get(Settings.posterBars),
      feature: p.get(Settings.featureStyle),
      solid: p.get(Settings.solid),
      corners: p.get(Settings.corners),
      surface: p.get(Settings.surface),
      badges: p.get(Settings.posterBadges),
      hearts: p.get(Settings.posterHearts),
      glow: p.get(Settings.glow),
      entrances: p.get(Settings.entrances),
      flights: p.get(Settings.flights),
      drift: p.get(Settings.drift),
    ),
  ),
);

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
    Haptics.strength = ref.setting(Settings.haptics);
    Haptics.onChoices = ref.setting(Settings.hapticChoices);
    Haptics.onPages = ref.setting(Settings.hapticPages);
    Motion.pace = ref.setting(Settings.pace);
    ref.watch(savesDataProvider);
    final textSize = ref.setting(Settings.textSize);
    final style = cardStyleOf(ref);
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
      theme: buildTheme(Brightness.light, accent, look: look, style: style),
      darkTheme: buildTheme(
        Brightness.dark,
        accent,
        look: look,
        pureBlack: black,
        style: style,
      ),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still ? true : null,
          textScaler: textSize == 1
              ? null
              : _LargerText(MediaQuery.textScalerOf(context), textSize),
        ),
        child: LockGate(child: ModeBar(child: child!)),
      ),
      scrollBehavior: const _ScrollBehavior(),
    );
  }
}

/// The text size of the device, and on top of that the one chosen here.
@immutable
class _LargerText extends TextScaler {
  const _LargerText(this._device, this._factor);

  final TextScaler _device;
  final double _factor;

  @override
  double scale(double fontSize) => _device.scale(fontSize) * _factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _LargerText &&
      other._device == _device &&
      other._factor == _factor;

  @override
  int get hashCode => Object.hash(_device, _factor);
}

/// Lets a mouse drag shelves and pages, as a finger would.
class _ScrollBehavior extends MaterialScrollBehavior {
  const _ScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
