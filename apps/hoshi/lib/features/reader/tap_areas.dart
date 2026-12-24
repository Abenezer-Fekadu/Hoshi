import 'package:material_ui/material_ui.dart';

import '../../core/preferences/preferences.dart';

/// What a tap in the reader does.
enum TapArea { back, menu, forward }

/// Tapping the sides turns the page; the middle shows or hides the controls.
TapArea tapAreaAt(double x, AppPreferences preferences) {
  final mode = preferences.get(Settings.readingMode);
  if (mode == ReadingMode.vertical ||
      !preferences.get(Settings.tapToTurn) ||
      (x > .3 && x < .7)) {
    return TapArea.menu;
  }
  final right = (x >= .7) != preferences.get(Settings.swapTaps);
  return right == (mode == ReadingMode.leftToRight)
      ? TapArea.forward
      : TapArea.back;
}

/// Shows for a moment where to tap, and which way the pages go.
class TapAreasHint extends StatefulWidget {
  const TapAreasHint(this.preferences, {super.key});

  final AppPreferences preferences;

  @override
  State<TapAreasHint> createState() => _TapAreasHintState();
}

class _TapAreasHintState extends State<TapAreasHint>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  late final _opacity = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 1),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 7),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 2),
  ]).animate(_time);

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium
        ?.copyWith(color: Colors.white);
    final areas = [
      for (final x in const [.1, .5, .9]) tapAreaAt(x, widget.preferences),
    ];
    Widget area(TapArea area, int flex) => Expanded(
      flex: flex,
      child: ColoredBox(
        color: switch (area) {
          TapArea.back => const Color(0x99B0482F),
          TapArea.menu => const Color(0x990B0D12),
          TapArea.forward => const Color(0x991F7A55),
        },
        child: Center(
          child: Text(switch (area) {
            TapArea.back => 'Back',
            TapArea.menu => 'Controls',
            TapArea.forward => 'Next',
          }, style: style),
        ),
      ),
    );
    return IgnorePointer(
      child: FadeTransition(
        opacity: _opacity,
        child: Stack(
          children: [
            if (areas.toSet().length == 1)
              Row(children: [area(TapArea.menu, 1)])
            else
              Row(
                children: [
                  area(areas[0], 3),
                  area(areas[1], 4),
                  area(areas[2], 3),
                ],
              ),
            Align(
              alignment: const Alignment(0, -.4),
              child: Text(
                widget.preferences.get(Settings.readingMode).label,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
