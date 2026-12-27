import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';

/// Material 3 dark and light theme definitions for the Morse detector UI.
abstract final class AppTheme {
  /// Oscilloscope-inspired dark theme (default).
  static ThemeData darkTheme() {
    const Color surface = Color(ChartConstants.colorSurfaceDark);
    const Color background = Color(ChartConstants.colorBackgroundDark);
    const Color elevated = Color(ChartConstants.colorSurfaceElevatedDark);
    const Color border = Color(ChartConstants.colorBorderDark);
    const Color primary = Color(ChartConstants.colorAccentCyan);
    const Color textPrimary = Color(ChartConstants.colorTextPrimaryDark);
    const Color textSecondary = Color(ChartConstants.colorTextSecondaryDark);

    const ColorScheme scheme = ColorScheme.dark(
      primary: primary,
      secondary: Color(ChartConstants.colorAccentEmerald),
      tertiary: Color(ChartConstants.colorAccentAmber),
      error: Color(ChartConstants.colorAccentRed),
      surface: surface,
      onSurface: textPrimary,
      outline: border,
      surfaceContainerHighest: elevated,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          side: const BorderSide(
            color: border,
            width: AppConstants.borderWidthThin,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingSm,
          vertical: AppConstants.spacingSm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(
            color: primary,
            width: AppConstants.borderWidthMedium,
          ),
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
        hintStyle: const TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
      ),
    );
  }

  /// High-contrast light theme alternative.
  static ThemeData lightTheme() {
    const Color surface = Color(ChartConstants.colorSurfaceLight);
    const Color background = Color(ChartConstants.colorBackgroundLight);
    const Color elevated = Color(ChartConstants.colorSurfaceElevatedLight);
    const Color border = Color(ChartConstants.colorBorderLight);
    const Color primary = Color(ChartConstants.colorAccentBlue);
    const Color textPrimary = Color(ChartConstants.colorTextPrimaryLight);
    const Color textSecondary = Color(ChartConstants.colorTextSecondaryLight);

    const ColorScheme scheme = ColorScheme.light(
      primary: primary,
      secondary: Color(ChartConstants.colorAccentEmerald),
      tertiary: Color(ChartConstants.colorAccentAmber),
      error: Color(ChartConstants.colorAccentRed),
      surface: surface,
      onSurface: textPrimary,
      outline: border,
      surfaceContainerHighest: elevated,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          side: const BorderSide(
            color: border,
            width: AppConstants.borderWidthThin,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingSm,
          vertical: AppConstants.spacingSm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: const BorderSide(
            color: primary,
            width: AppConstants.borderWidthMedium,
          ),
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
        hintStyle: const TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
      ),
    );
  }
}
