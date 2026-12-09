import 'package:flutter/material.dart';

/// Warm, earthy color palette for My Assistant.
abstract final class AppColors {
  // Primary & Accent
  static const Color forestGreen = Color(0xFF087653);
  static const Color deepGreen = Color(0xFF064A36);
  static const Color vividGreen = Color(0xFF12A875);
  static const Color paleMint = Color(0xFFE1F2E9);
  static const Color glassWhite = Color(0xDFFFFFFF);
  static const Color terracotta = Color(0xFFD99061);
  static const Color burntOrange = Color(0xFFB96B42);

  // Backgrounds & Surfaces
  static const Color warmCream = Color(0xFFF5E9D5);
  static const Color softIvory = Color(0xFFFFF5E5);
  static const Color warmSurfaceTint = Color(0xFFF0DFC4);

  // Typography & Borders
  static const Color darkText = Color(0xFF29372F);
  static const Color mutedText = Color(0xFF59675F);
  static const Color softBorder = Color(0xFFD9DDCE);

  // Semantic
  static const Color success = Color(0xFF174D36);
  static const Color error = Color(0xFFB84738);

  // Semantic aliases used across modules
  static const Color primary = forestGreen;
  static const Color secondary = terracotta;
  static const Color accent = burntOrange;
  static const Color background = warmCream;
  static const Color surface = softIvory;
  static const Color primaryText = darkText;
  static const Color secondaryText = mutedText;
  static const Color border = softBorder;
}

/// 8-point spacing and consistent corner-radius design tokens.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double page = 20;
  static const double lg = 24;
  static const double xl = 32;

  static const double cardRadius = 22;
  static const double buttonRadius = 18;
  static const double searchRadius = 20;
  static const double dialogRadius = 24;
  static const double iconBoxRadius = 14;
}

abstract final class AppTheme {
  static ThemeData get light {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.forestGreen,
      onPrimary: AppColors.softIvory,
      primaryContainer: AppColors.paleMint,
      onPrimaryContainer: AppColors.deepGreen,
      secondary: AppColors.terracotta,
      onSecondary: AppColors.softIvory,
      secondaryContainer: Color(0xFFF7E2D2),
      onSecondaryContainer: AppColors.burntOrange,
      tertiary: AppColors.burntOrange,
      onTertiary: AppColors.softIvory,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: Color(0xFFF8DDD9),
      onErrorContainer: Color(0xFF7A261B),
      surface: AppColors.softIvory,
      onSurface: AppColors.darkText,
      onSurfaceVariant: AppColors.mutedText,
      surfaceContainerLowest: AppColors.softIvory,
      surfaceContainerLow: AppColors.warmCream,
      surfaceContainer: AppColors.softIvory,
      surfaceContainerHigh: Color(0xFFE9F0E8),
      surfaceContainerHighest: AppColors.softBorder,
      outline: AppColors.softBorder,
      outlineVariant: AppColors.softBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.warmCream,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.warmCream,
        foregroundColor: AppColors.darkText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.darkText,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.darkText,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        headlineSmall: TextStyle(
          color: AppColors.darkText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          color: AppColors.darkText,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: AppColors.darkText,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: TextStyle(
          color: AppColors.darkText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: AppColors.darkText,
          fontSize: 15,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          color: AppColors.darkText,
          fontSize: 14,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          color: AppColors.mutedText,
          fontSize: 12.5,
          height: 1.35,
        ),
        labelLarge: TextStyle(
          color: AppColors.darkText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: TextStyle(
          color: AppColors.mutedText,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.glassWhite,
        elevation: 1,
        shadowColor: AppColors.deepGreen.withValues(alpha: 0.07),
        surfaceTintColor: Colors.white,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.92)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.softIvory,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.dialogRadius),
          side: const BorderSide(color: AppColors.softBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.glassWhite,
        labelStyle: const TextStyle(color: AppColors.mutedText),
        hintStyle: const TextStyle(color: AppColors.mutedText),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: const BorderSide(color: AppColors.softBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: const BorderSide(color: AppColors.softBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: const BorderSide(
            color: AppColors.forestGreen,
            width: 1.6,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.forestGreen,
          foregroundColor: AppColors.softIvory,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.forestGreen,
          backgroundColor: AppColors.softIvory,
          side: const BorderSide(color: AppColors.softBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.softIvory,
        selectedColor: AppColors.vividGreen.withValues(alpha: 0.23),
        side: const BorderSide(color: AppColors.softBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(
          color: AppColors.darkText,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: AppColors.softIvory,
          selectedBackgroundColor: AppColors.forestGreen,
          selectedForegroundColor: AppColors.softIvory,
          foregroundColor: AppColors.darkText,
          side: const BorderSide(color: AppColors.softBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.softBorder,
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.deepGreen,
        contentTextStyle: const TextStyle(color: AppColors.softIvory),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
