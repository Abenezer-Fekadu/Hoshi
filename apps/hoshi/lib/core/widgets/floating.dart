import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// The raised, rounded surface of everything that floats over a page: the
/// dock, the action bar of a title, and the reader's controls.
class FloatingPanel extends StatelessWidget {
  const FloatingPanel({super.key, required this.child, this.radius = 34});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(8, 10, 16, dark ? .5 : .16),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: child,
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
        borderRadius: BorderRadius.circular(22),
      ),
      child: SizedBox(
        width: width * options.length,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: Motion.of(context, Motion.glide),
              curve: Motion.spring,
              alignment: Alignment(last == 0 ? 0 : index / last * 2 - 1, 0),
              child: Container(
                width: width,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(18),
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
                        HapticFeedback.selectionClick().ignore();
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
