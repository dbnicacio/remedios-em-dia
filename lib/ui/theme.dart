import 'package:flutter/material.dart';

/// Cores do armário de remédios: violeta genciana (ações), boldo (tomado),
/// iodo (atenção) e mercurocromo (erro), sobre o cinza frio da cartela.
/// A justificativa e as regras de uso estão em DESIGN.md.
const _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF43269B),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE0DBF8),
  onPrimaryContainer: Color(0xFF24105F),
  secondary: Color(0xFF1D6847),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFD0EBDC),
  onSecondaryContainer: Color(0xFF0B3A26),
  tertiary: Color(0xFF8A4300),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFDFC0),
  onTertiaryContainer: Color(0xFF4A2400),
  error: Color(0xFFB3123F),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAE0),
  onErrorContainer: Color(0xFF5C0019),
  surface: Color(0xFFEFF1F5),
  onSurface: Color(0xFF1A1730),
  onSurfaceVariant: Color(0xFF4D4A62),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF8F9FB),
  surfaceContainer: Color(0xFFE6E9EF),
  surfaceContainerHigh: Color(0xFFDDE1E9),
  surfaceContainerHighest: Color(0xFFD3D8E2),
  outline: Color(0xFF737087),
  outlineVariant: Color(0xFFC4C7D3),
  inverseSurface: Color(0xFF2B2840),
  onInverseSurface: Color(0xFFF3F1FA),
  inversePrimary: Color(0xFFC6BCFF),
);

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFC6BCFF),
  onPrimary: Color(0xFF270F70),
  primaryContainer: Color(0xFF46309A),
  onPrimaryContainer: Color(0xFFE9E4FF),
  secondary: Color(0xFF8FD6B1),
  onSecondary: Color(0xFF003823),
  secondaryContainer: Color(0xFF1B4C37),
  onSecondaryContainer: Color(0xFFC3F0D7),
  tertiary: Color(0xFFFFB87A),
  onTertiary: Color(0xFF4A2400),
  tertiaryContainer: Color(0xFF653100),
  onTertiaryContainer: Color(0xFFFFDFC0),
  error: Color(0xFFFFB2BF),
  onError: Color(0xFF66001E),
  errorContainer: Color(0xFF86112F),
  onErrorContainer: Color(0xFFFFDAE0),
  surface: Color(0xFF171624),
  onSurface: Color(0xFFE9E7F3),
  onSurfaceVariant: Color(0xFFC5C2D6),
  surfaceContainerLowest: Color(0xFF211F31),
  surfaceContainerLow: Color(0xFF1D1B2B),
  surfaceContainer: Color(0xFF282639),
  surfaceContainerHigh: Color(0xFF323044),
  surfaceContainerHighest: Color(0xFF3D3B50),
  outline: Color(0xFF928FA6),
  outlineVariant: Color(0xFF494659),
  inverseSurface: Color(0xFFE9E7F3),
  onInverseSurface: Color(0xFF2B2840),
  inversePrimary: Color(0xFF43269B),
);

const _peopleLight = [
  Color(0xFF43269B), Color(0xFF0B6474), Color(0xFFA02B5F), //
  Color(0xFF3F651B), Color(0xFF94441B), Color(0xFF2856A5),
];
const _peopleDark = [
  Color(0xFFC6BCFF), Color(0xFF86D2E3), Color(0xFFFFB0CE), //
  Color(0xFFB3D88B), Color(0xFFFFB595), Color(0xFFAEC6FF),
];
const personColorNames = [
  'Violeta', 'Petróleo', 'Rosa', 'Verde', 'Canela', 'Azul', //
];

Color personColor(BuildContext context, int index) {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? _peopleDark
      : _peopleLight;
  return colors[index % colors.length];
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? _dark : _light;
  final base = ThemeData(colorScheme: c, fontFamily: 'Atkinson');
  final t = base.textTheme;
  const numerals = [FontFeature.tabularFigures()];
  final text = t.copyWith(
    displayMedium: t.displayMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
      fontFeatures: numerals,
    ),
    headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: t.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: numerals,
    ),
    // Tamanho explícito: este estilo também é usado fora do texto localizado,
    // que é quem define os tamanhos padrão.
    titleLarge: t.titleLarge?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      fontFeatures: numerals,
    ),
    titleMedium: t.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 17, letterSpacing: 0),
    bodyMedium: t.bodyMedium?.copyWith(
      fontSize: 16,
      letterSpacing: 0,
      fontFeatures: numerals,
    ),
    bodySmall: t.bodySmall?.copyWith(fontSize: 14, letterSpacing: 0),
    labelLarge: t.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    labelMedium: t.labelMedium?.copyWith(fontSize: 14, letterSpacing: 0),
  );
  const buttonSize = Size(64, 48);
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.surface,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(color: c.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: text.labelLarge,
        side: BorderSide(color: c.outline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: buttonSize,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.outline),
      ),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surfaceContainerLowest,
      indicatorColor: c.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.surfaceContainerLowest,
      indicatorColor: c.primaryContainer,
    ),
    chipTheme: ChipThemeData(
      labelStyle: text.labelMedium?.copyWith(color: c.onSurface),
      backgroundColor: c.surfaceContainerLowest,
      selectedColor: c.primaryContainer,
      side: BorderSide(color: c.outline),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.onInverseSurface),
    ),
    dividerTheme: DividerThemeData(color: c.outlineVariant, space: 1),
  );
}
