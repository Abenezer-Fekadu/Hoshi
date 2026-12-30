import 'package:material_ui/material_ui.dart';

import '../../core/preferences/preferences.dart';
import 'reader_look.dart';

/// What a tap in the reader does.
enum TapArea { back, menu, forward }

/// Whether taps turn pages at all with this [look].
bool tapsTurn(ReaderLook look, AppPreferences preferences) =>
    preferences.get(look.isStrip ? Settings.stripTaps : Settings.tapToTurn);

/// What a tap [at] a point does, as shares of the width and height.
TapArea tapAreaAt(Offset at, ReaderLook look, AppPreferences preferences) {
  if (!tapsTurn(look, preferences)) return TapArea.menu;
  int third(double share) => share <= .3
      ? 0
      : share < .7
      ? 1
      : 2;
  return tapAreaOf(
    preferences.get(Settings.tapZones),
    third(at.dx),
    third(at.dy),
    mirrored:
        preferences.get(Settings.swapTaps) !=
        (look.direction == ReaderDirection.rightToLeft),
    flipped: preferences.get(Settings.flipTaps),
  );
}

/// The same for one of nine fields, each counted from 0.
TapArea tapAreaOf(
  TapZones zones,
  int column,
  int row, {
  bool mirrored = false,
  bool flipped = false,
}) {
  if (mirrored) column = 2 - column;
  if (flipped) row = 2 - row;
  return switch (zones) {
    TapZones.sides => TapArea.values[column],
    TapZones.corner => TapArea.values[row == 1 ? column : row],
    TapZones.wide =>
      row == 0
          ? TapArea.menu
          : column == 0
          ? TapArea.back
          : TapArea.forward,
    TapZones.edges =>
      column != 1
          ? TapArea.forward
          : row == 2
          ? TapArea.back
          : TapArea.menu,
  };
}

/// Shows for a moment where to tap, and which way the pages go.
class TapAreasHint extends StatefulWidget {
  const TapAreasHint(this.look, this.preferences, {super.key});

  final ReaderLook look;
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
    TapArea at(int column, int row) => tapAreaAt(
      Offset(.1 + column * .4, .1 + row * .4),
      widget.look,
      widget.preferences,
    );
    // Its name once in each area that is on its own.
    bool named(int column, int row) =>
        row == 1 ||
        ![for (var x = 0; x < 3; x++) at(x, 1)].contains(at(column, row)) &&
            column == 1;
    Widget area(TapArea area, int flex, {required bool named}) => Expanded(
      flex: flex,
      child: ColoredBox(
        color: switch (area) {
          TapArea.back => const Color(0x99B0482F),
          TapArea.menu => const Color(0x990B0D12),
          TapArea.forward => const Color(0x991F7A55),
        },
        child: Center(
          child: !named
              ? null
              : Text(switch (area) {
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
            if (!tapsTurn(widget.look, widget.preferences))
              Row(children: [area(TapArea.menu, 1, named: true)])
            else
              Column(
                children: [
                  for (var row = 0; row < 3; row++)
                    Expanded(
                      flex: row == 1 ? 4 : 3,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var column = 0; column < 3; column++)
                            area(
                              at(column, row),
                              column == 1 ? 4 : 3,
                              named: named(column, row),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            Align(
              alignment: const Alignment(0, -.4),
              child: Text(widget.look.direction.label, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
