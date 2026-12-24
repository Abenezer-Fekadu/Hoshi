import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:material_ui/material_ui.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
  return x > y ? x / y : y / x;
}

void main() {
  test('text is readable in every theme with every accent', () {
    for (final look in Look.values) {
      for (final accent in Accent.values) {
        for (final (brightness, black) in [
          (Brightness.light, false),
          (Brightness.dark, false),
          (Brightness.dark, true),
        ]) {
          final colors = buildTheme(
            brightness,
            accent,
            look: look,
            pureBlack: black,
          ).colorScheme;
          void readable(String what, Color text, Color behind) => expect(
            _contrast(text, behind),
            greaterThanOrEqualTo(4.5),
            reason: '$what: ${look.name}, ${accent.name}, $brightness, $black',
          );
          for (final behind in [colors.surface, colors.surfaceContainer]) {
            readable('text', colors.onSurface, behind);
            readable('muted', colors.onSurfaceVariant, behind);
            readable('accent', colors.primary, behind);
          }
          readable(
            'muted on raised',
            colors.onSurfaceVariant,
            colors.surfaceContainerHighest,
          );
          readable('button', colors.onPrimary, colors.primary);
        }
      }
    }
  });
}
