import 'package:material_ui/material_ui.dart';

/// StopMate's calm, high-legibility transit design system.
///
/// Designed around low-glare paper surfaces for daytime readability and
/// deep slate-charcoal surfaces for night commuters.
class StopMateColors {
  const StopMateColors._();

  // Brand & Semantic Palette
  static const Color deepTransit = Color(0xFF132A2E);
  static const Color signalTeal = Color(0xFF1D6A5D);
  static const Color signalTealSoft = Color(0xFFE3F0ED);
  static const Color warmAmber = Color(0xFFC47412);
  static const Color warmAmberSoft = Color(0xFFFBF1E2);
  static const Color alertRed = Color(0xFFB83227);
  static const Color alertRedSoft = Color(0xFFFAEAE8);

  // Light Surface Palette
  static const Color paperBackground = Color(0xFFF7F6F2);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color hairlineBorder = Color(0xFFE3E0D7);
  static const Color inkPrimary = Color(0xFF161D1F);
  static const Color inkSecondary = Color(0xFF5A6568);
  static const Color inkMuted = Color(0xFF849093);

  // Dark Surface Palette
  static const Color nightBackground = Color(0xFF0E1517);
  static const Color nightSurface = Color(0xFF162023);
  static const Color nightSurfaceElevated = Color(0xFF1D292D);
  static const Color nightBorder = Color(0xFF28363A);
  static const Color nightInkPrimary = Color(0xFFF0F3F2);
  static const Color nightInkSecondary = Color(0xFFA0AEB0);
}

class StopMateTheme {
  const StopMateTheme._();

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: StopMateColors.deepTransit,
      onPrimary: Colors.white,
      primaryContainer: StopMateColors.signalTealSoft,
      onPrimaryContainer: StopMateColors.deepTransit,
      secondary: StopMateColors.signalTeal,
      onSecondary: Colors.white,
      secondaryContainer: StopMateColors.signalTealSoft,
      onSecondaryContainer: StopMateColors.deepTransit,
      tertiary: StopMateColors.warmAmber,
      onTertiary: Colors.white,
      tertiaryContainer: StopMateColors.warmAmberSoft,
      onTertiaryContainer: Color(0xFF4A2A00),
      error: StopMateColors.alertRed,
      onError: Colors.white,
      errorContainer: StopMateColors.alertRedSoft,
      onErrorContainer: StopMateColors.alertRed,
      surface: StopMateColors.cardSurface,
      onSurface: StopMateColors.inkPrimary,
      surfaceContainerHighest: Color(0xFFECEAE2),
      onSurfaceVariant: StopMateColors.inkSecondary,
      outline: StopMateColors.hairlineBorder,
      outlineVariant: StopMateColors.hairlineBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: StopMateColors.paperBackground,
      cardColor: StopMateColors.cardSurface,
      borderColor: StopMateColors.hairlineBorder,
      inkPrimary: StopMateColors.inkPrimary,
      inkSecondary: StopMateColors.inkSecondary,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF55B8A6),
      onPrimary: Color(0xFF08201B),
      primaryContainer: Color(0xFF163D36),
      onPrimaryContainer: Color(0xFFD5F2EC),
      secondary: Color(0xFF69C5B4),
      onSecondary: Color(0xFF08201B),
      secondaryContainer: Color(0xFF1B3A35),
      onSecondaryContainer: Color(0xFFD5F2EC),
      tertiary: Color(0xFFE8A449),
      onTertiary: Color(0xFF331D00),
      tertiaryContainer: Color(0xFF3F2B0D),
      onTertiaryContainer: Color(0xFFFDE5C2),
      error: Color(0xFFE57368),
      onError: Color(0xFF3A0905),
      errorContainer: Color(0xFF441815),
      onErrorContainer: Color(0xFFFAD2CE),
      surface: StopMateColors.nightSurface,
      onSurface: StopMateColors.nightInkPrimary,
      surfaceContainerHighest: StopMateColors.nightSurfaceElevated,
      onSurfaceVariant: StopMateColors.nightInkSecondary,
      outline: StopMateColors.nightBorder,
      outlineVariant: StopMateColors.nightBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: StopMateColors.nightBackground,
      cardColor: StopMateColors.nightSurface,
      borderColor: StopMateColors.nightBorder,
      inkPrimary: StopMateColors.nightInkPrimary,
      inkSecondary: StopMateColors.nightInkSecondary,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required Color cardColor,
    required Color borderColor,
    required Color inkPrimary,
    required Color inkSecondary,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: inkPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: inkSecondary, fontSize: 15),
        labelStyle: TextStyle(color: inkSecondary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        indicatorColor: colorScheme.primaryContainer,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? colorScheme.onSurface : inkSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
