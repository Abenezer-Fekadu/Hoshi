import 'package:material_ui/material_ui.dart';

import 'card_style.dart';

/// The surfaces of a [Look], from the back to the front, and its accent.
typedef Palette = ({Color background, Color panel, Color raised, Color accent});

/// A theme people can choose. Each works in light and dark.
enum Look {
  hoshi(
    'Hoshi',
    (
      background: Color(0xFFF5F6F8),
      panel: Colors.white,
      raised: Color(0xFFE6E9EE),
      accent: Color(0xFFC23C25),
    ),
    (
      background: Color(0xFF0D0F14),
      panel: Color(0xFF191C23),
      raised: Color(0xFF252A33),
      accent: Color(0xFFFF8468),
    ),
  ),
  sakura(
    'Sakura',
    (
      background: Color(0xFFFCF2F5),
      panel: Colors.white,
      raised: Color(0xFFF4E0E7),
      accent: Color(0xFFB52D5C),
    ),
    (
      background: Color(0xFF180F14),
      panel: Color(0xFF251920),
      raised: Color(0xFF37262F),
      accent: Color(0xFFFF9DBB),
    ),
  ),
  matcha(
    'Matcha',
    (
      background: Color(0xFFF2F6EC),
      panel: Colors.white,
      raised: Color(0xFFE0E9D4),
      accent: Color(0xFF42691E),
    ),
    (
      background: Color(0xFF0D130D),
      panel: Color(0xFF182118),
      raised: Color(0xFF263326),
      accent: Color(0xFFB0D67F),
    ),
  ),
  lagoon(
    'Lagoon',
    (
      background: Color(0xFFEDF6F6),
      panel: Colors.white,
      raised: Color(0xFFD7E8E8),
      accent: Color(0xFF00656E),
    ),
    (
      background: Color(0xFF071316),
      panel: Color(0xFF112125),
      raised: Color(0xFF1D3237),
      accent: Color(0xFF63D3DB),
    ),
  ),
  midnight(
    'Midnight',
    (
      background: Color(0xFFF0F4FC),
      panel: Colors.white,
      raised: Color(0xFFDCE5F6),
      accent: Color(0xFF2B56BF),
    ),
    (
      background: Color(0xFF080E1E),
      panel: Color(0xFF131C33),
      raised: Color(0xFF202C4B),
      accent: Color(0xFF8FB4FF),
    ),
  ),
  wisteria(
    'Wisteria',
    (
      background: Color(0xFFF6F2FC),
      panel: Colors.white,
      raised: Color(0xFFE7DFF5),
      accent: Color(0xFF7040B3),
    ),
    (
      background: Color(0xFF130E1D),
      panel: Color(0xFF20192E),
      raised: Color(0xFF312744),
      accent: Color(0xFFC9A8FF),
    ),
  ),
  paper(
    'Paper',
    (
      background: Color(0xFFF6EEDF),
      panel: Color(0xFFFFFAF0),
      raised: Color(0xFFE9DDC6),
      accent: Color(0xFF80490A),
    ),
    (
      background: Color(0xFF17120B),
      panel: Color(0xFF241D14),
      raised: Color(0xFF362C1F),
      accent: Color(0xFFEDB86A),
    ),
  ),
  ink(
    'Ink',
    (
      background: Color(0xFFF6F6F6),
      panel: Colors.white,
      raised: Color(0xFFE6E6E6),
      accent: Color(0xFF232323),
    ),
    (
      background: Color(0xFF0E0E0E),
      panel: Color(0xFF1B1B1B),
      raised: Color(0xFF2B2B2B),
      accent: Color(0xFFEDEDED),
    ),
  );

  const Look(this.label, this.light, this.dark);

  final String label;
  final Palette light;
  final Palette dark;

  Palette of(Brightness brightness) =>
      brightness == Brightness.light ? light : dark;
}

/// Accent colours to use in place of the one that comes with the [Look]. Each
/// has a deep tone for light mode and a bright one for dark mode, so text in
/// the accent colour stays readable on both.
enum Accent {
  own("The theme's own", null, null),
  vermilion('Vermilion', Color(0xFFC23C25), Color(0xFFFF8468)),
  indigo('Indigo', Color(0xFF3F5BC9), Color(0xFF9AAEFF)),
  pine('Pine', Color(0xFF1C7457), Color(0xFF62CFA6)),
  plum('Plum', Color(0xFF8A46AE), Color(0xFFD7A0F0)),
  gold('Gold', Color(0xFF865C00), Color(0xFFF0BE55));

  const Accent(this.label, this._onLight, this._onDark);

  final String label;
  final Color? _onLight;
  final Color? _onDark;

  Color of(Look look, Brightness brightness) =>
      (brightness == Brightness.light ? _onLight : _onDark) ??
      look.of(brightness).accent;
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
  Look look = Look.hoshi,
  bool pureBlack = false,
  CardStyle style = const CardStyle(),
}) {
  BorderRadius corner(double radius) =>
      BorderRadius.circular(radius * style.corners.share);
  final dark = brightness == Brightness.dark;
  final primary = accent.of(look, brightness);
  final palette = look.of(brightness);
  final black = dark && pureBlack;
  final background = black ? Colors.black : palette.background;
  final panel = black
      ? Color.lerp(Colors.black, palette.panel, .7)!
      : palette.panel;
  final raised = palette.raised;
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
        outline: Color.lerp(raised, text, .2),
        outlineVariant: Color.lerp(raised, text, .04),
        surfaceTint: Colors.transparent,
      );

  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: background,
  );
  final fonts = base.textTheme;
  return base.copyWith(
    extensions: [style],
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
      color: style.surface == CardSurface.outlined ? Colors.transparent : panel,
      elevation: style.surface == CardSurface.raised ? (dark ? 6 : 3) : 0,
      shadowColor: Color.fromRGBO(8, 10, 16, dark ? .9 : .4),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: corner(cornerRadius),
        side: style.surface == CardSurface.outlined
            ? BorderSide(color: scheme.outline, width: 1.4)
            : BorderSide.none,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(borderRadius: corner(30)),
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
        borderRadius: corner(cornerRadius),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: raised,
      selectedColor: text,
      checkmarkColor: background,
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
      shape: RoundedRectangleBorder(borderRadius: corner(20)),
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
