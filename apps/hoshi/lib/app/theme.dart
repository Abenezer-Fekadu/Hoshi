import 'package:material_ui/material_ui.dart';

/// Accent colours. Each has a deep tone for light mode and a bright one for
/// dark mode, so text in the accent colour stays readable on both.
enum Accent {
  vermilion('Vermilion', Color(0xFFC23C25), Color(0xFFFF8468)),
  indigo('Indigo', Color(0xFF3F5BC9), Color(0xFF9AAEFF)),
  pine('Pine', Color(0xFF1C7457), Color(0xFF62CFA6)),
  plum('Plum', Color(0xFF8A46AE), Color(0xFFD7A0F0)),
  gold('Gold', Color(0xFF865C00), Color(0xFFF0BE55));

  const Accent(this.label, this.onLight, this.onDark);

  final String label;
  final Color onLight;
  final Color onDark;

  Color of(Brightness brightness) =>
      brightness == Brightness.light ? onLight : onDark;
}

/// Spacing between unrelated blocks, and the page margin.
const double gutter = 20;
const double cornerRadius = 24;

/// From this width the app uses side navigation and side-by-side layouts.
const double wideBreakpoint = 760;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideBreakpoint;

ThemeData buildTheme(
  Brightness brightness,
  Accent accent, {
  bool pureBlack = false,
}) {
  final dark = brightness == Brightness.dark;
  final primary = accent.of(brightness);
  final black = dark && pureBlack;
  final background = black
      ? Colors.black
      : dark
      ? const Color(0xFF0D0F14)
      : const Color(0xFFF5F6F8);
  final panel = black
      ? const Color(0xFF121419)
      : dark
      ? const Color(0xFF191C23)
      : Colors.white;
  final raised = dark ? const Color(0xFF252A33) : const Color(0xFFE6E9EE);
  final text = dark ? const Color(0xFFF1F2F4) : const Color(0xFF16191D);
  final muted = dark ? const Color(0xFFA4ABB6) : const Color(0xFF596270);

  final scheme =
      ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
        primary: primary,
        onPrimary: dark ? const Color(0xFF16191D) : Colors.white,
        secondaryContainer: Color.alphaBlend(
          primary.withValues(alpha: dark ? .22 : .14),
          background,
        ),
        onSecondaryContainer: text,
        surface: background,
        onSurface: text,
        onSurfaceVariant: muted,
        surfaceContainerLowest: background,
        surfaceContainerLow: panel,
        surfaceContainer: panel,
        surfaceContainerHigh: panel,
        surfaceContainerHighest: raised,
        outline: dark ? const Color(0xFF4A515C) : const Color(0xFFB4BBC5),
        outlineVariant: dark
            ? const Color(0xFF2C313A)
            : const Color(0xFFDDE0E5),
        surfaceTint: Colors.transparent,
      );

  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: background,
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(cornerRadius),
  );
  final fonts = base.textTheme;
  return base.copyWith(
    textTheme: fonts.copyWith(
      headlineMedium: fonts.headlineMedium?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        height: 1.1,
      ),
      headlineSmall: fonts.headlineSmall?.copyWith(
        fontSize: 26,
        height: 1.15,
        fontWeight: FontWeight.w800,
        letterSpacing: -.5,
      ),
      titleLarge: fonts.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.3,
      ),
      titleMedium: fonts.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      titleSmall: fonts.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.3,
      ),
      bodyLarge: fonts.bodyLarge?.copyWith(
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        height: 1.55,
      ),
      bodyMedium: fonts.bodyMedium?.copyWith(
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      bodySmall: fonts.bodySmall?.copyWith(
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      labelLarge: fonts.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: shape,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        foregroundColor: text,
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: raised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      // An "underline" without a line keeps the label inside the field.
      border: UnderlineInputBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: raised,
      selectedColor: text,
      labelStyle: TextStyle(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w700,
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? background : muted,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: raised,
      actionTextColor: scheme.primary,
      contentTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w600,
        color: text,
      ),
      shape: const StadiumBorder(),
    ),
  );
}
