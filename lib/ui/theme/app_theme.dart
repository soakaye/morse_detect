import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';

/// Material 3 dark and light theme definitions using tonal surface hierarchy.
abstract final class AppTheme {
  /// Oscilloscope-inspired dark theme (default).
  static ThemeData darkTheme() {
    const Color background = Color(ChartConstants.colorBackgroundDark);
    const Color surface = Color(ChartConstants.colorSurfaceDark);
    const Color elevated = Color(ChartConstants.colorSurfaceElevatedDark);
    const Color border = Color(ChartConstants.colorBorderDark);
    const Color primary = Color(ChartConstants.colorAccentCyan);
    const Color textPrimary = Color(ChartConstants.colorTextPrimaryDark);
    const Color textSecondary = Color(ChartConstants.colorTextSecondaryDark);

    final ColorScheme scheme = ColorScheme.dark(
      primary: primary,
      secondary: const Color(ChartConstants.colorAccentEmerald),
      tertiary: const Color(ChartConstants.colorAccentAmber),
      error: const Color(ChartConstants.colorAccentRed),
      surface: background,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border.withValues(alpha: AppConstants.opacityOutlineDark),
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: elevated,
      surfaceContainerHighest: elevated,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      scheme: scheme,
      background: background,
      surface: surface,
      elevated: elevated,
      border: border.withValues(alpha: AppConstants.opacityBorderDark),
      primary: primary,
      textSecondary: textSecondary,
    );
  }

  /// High-contrast light theme alternative.
  static ThemeData lightTheme() {
    const Color background = Color(ChartConstants.colorBackgroundLight);
    const Color surface = Color(ChartConstants.colorSurfaceLight);
    const Color elevated = Color(ChartConstants.colorSurfaceElevatedLight);
    const Color border = Color(ChartConstants.colorBorderLight);
    const Color primary = Color(ChartConstants.colorAccentBlue);
    const Color textPrimary = Color(ChartConstants.colorTextPrimaryLight);
    const Color textSecondary = Color(ChartConstants.colorTextSecondaryLight);

    final ColorScheme scheme = ColorScheme.light(
      primary: primary,
      secondary: const Color(ChartConstants.colorAccentEmerald),
      tertiary: const Color(ChartConstants.colorAccentAmber),
      error: const Color(ChartConstants.colorAccentRed),
      surface: background,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border.withValues(alpha: AppConstants.opacityOutlineLight),
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: elevated,
      surfaceContainerHigh: elevated,
      surfaceContainerHighest: elevated,
    );

    return _buildTheme(
      brightness: Brightness.light,
      scheme: scheme,
      background: background,
      surface: surface,
      elevated: elevated,
      border: border.withValues(alpha: AppConstants.opacityMuted),
      primary: primary,
      textSecondary: textSecondary,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required Color surface,
    required Color elevated,
    required Color border,
    required Color primary,
    required Color textSecondary,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0.0,
        scrolledUnderElevation: 0.0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0.0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: background,
        indicatorColor: primary.withValues(
          alpha: AppConstants.opacityNavIndicator,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(
          alpha: AppConstants.opacityNavIndicator,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: border,
        thickness: AppConstants.borderWidthThin,
        space: AppConstants.borderWidthThin,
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
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSm),
          borderSide: BorderSide(
            color: primary,
            width: AppConstants.borderWidthMedium,
          ),
        ),
        labelStyle: TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
        hintStyle: TextStyle(
          color: textSecondary,
          fontSize: AppConstants.fontSizeSm,
        ),
      ),
    );
  }
}
