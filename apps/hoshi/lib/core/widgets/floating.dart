import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../haptics.dart';
import 'motion.dart';

/// The raised, rounded surface of everything that floats over a page: the
/// dock, the action bar of a title, and the reader's controls.
class FloatingPanel extends StatelessWidget {
  const FloatingPanel({
    super.key,
    required this.child,
    this.radius = 34,
    this.opacity,
  });

  final Widget child;
  final double radius;

  /// Below 1 it is frosted glass: what lies behind it shines through, but too
  /// blurred to be in the way of what is on it. Null for what the person wants.
  final double? opacity;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final corners = context.corner(radius);
    final opacity = this.opacity ?? CardStyle.of(context).solid;
    final glass = opacity < 1;
    final surface = BoxDecoration(
      color: colors.surfaceContainerHigh.withValues(alpha: opacity),
      borderRadius: corners,
      border: Border.all(
        color: glass
            ? colors.onSurface.withValues(alpha: .14)
            : colors.outlineVariant,
      ),
    );
    final shadow = [
      BoxShadow(
        color: Color.fromRGBO(
          8,
          10,
          16,
          !dark
              ? .16
              : glass
              ? .26
              : .5,
        ),
        blurRadius: glass ? 18 : 28,
        offset: glass ? Offset.zero : const Offset(0, 10),
        // It would be seen through the glass.
        blurStyle: glass ? BlurStyle.outer : BlurStyle.normal,
      ),
    ];
    return DecoratedBox(
      decoration: glass
          ? BoxDecoration(borderRadius: corners, boxShadow: shadow)
          : surface.copyWith(boxShadow: shadow),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: glass
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: DecoratedBox(
                  decoration: surface,
                  // Not a muted color, as anything may be behind it.
                  child: IconButtonTheme(
                    data: IconButtonThemeData(
                      style: ButtonStyle(
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.disabled)
                              ? colors.onSurface.withValues(alpha: .35)
                              : states.contains(WidgetState.selected)
                              ? colors.primary
                              : colors.onSurface,
                        ),
                      ),
                    ),
                    child: child,
                  ),
                ),
              )
            : child,
      ),
    );
  }
}

/// A round button for the corners of a page, readable over any picture.
class FloatingIconButton extends StatelessWidget {
  const FloatingIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Pressable(
      onTap: onTap,
      label: label,
      child: FloatingPanel(
        radius: 24,
        child: SizedBox.square(dimension: 46, child: Icon(icon, size: 22)),
      ),
    ),
  );
}

/// A choice between a few words, with a thumb that slides to the chosen one.
class PillSwitch<T> extends StatelessWidget {
  const PillSwitch({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.optionWidth = 76,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double optionWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) => _build(
      context,
      // Narrower options where there is not enough room for all.
      math.min(
        MediaQuery.textScalerOf(context).scale(optionWidth),
        (space.maxWidth - 8) / options.length,
      ),
    ),
  );

  Widget _build(BuildContext context, double width) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = options.keys.toList().indexOf(value);
    final last = options.length - 1;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: context.corner(22),
      ),
      child: SizedBox(
        width: width * options.length,
        child: Stack(
          children: [
            // Nothing is chosen when it is a mixture of the options.
            if (index >= 0)
              AnimatedAlign(
                duration: Motion.of(context, Motion.glide),
                curve: Motion.spring,
                alignment: Alignment(last == 0 ? 0 : index / last * 2 - 1, 0),
                child: Container(
                  width: width,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: context.corner(18),
                  ),
                ),
              ),
            Row(
              children: [
                for (final MapEntry(:key, value: label) in options.entries)
                  SizedBox(
                    width: width,
                    height: double.infinity,
                    child: Pressable(
                      onTap: () {
                        Haptics.choose();
                        onChanged(key);
                      },
                      selected: key == value,
                      radius: 18,
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: Motion.of(context, Motion.quick),
                          style: theme.textTheme.labelLarge!.copyWith(
                            color: key == value
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label, maxLines: 1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the end of a scrolling page clear of whatever floats over it.
class BottomClearance extends StatelessWidget {
  const BottomClearance({super.key});

  static double of(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + 24;

  @override
  Widget build(BuildContext context) => SizedBox(height: of(context));
}
