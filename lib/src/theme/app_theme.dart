import 'package:flutter/material.dart';

/// Atmospheric Sky Assistant color palette inspired by twilight mountains and soft lavender skies.
abstract final class AppColors {
  // Brand Violet & Sky Accents
  static const Color skyViolet = Color(0xFF6A48E8);
  static const Color skyVioletDeep = Color(0xFF5232C9);
  static const Color skyVioletLight = Color(0xFF8C6DF8);
  static const Color lavenderMist = Color(0xFFEEEBFC);
  static const Color lavenderSoft = Color(0xFFE3DDF8);

  // Feature Accent Colors
  static const Color skyBlue = Color(0xFF4B8CF5);
  static const Color skyBlueLight = Color(0xFFE7F0FE);
  static const Color mintTeal = Color(0xFF2CC29E);
  static const Color mintTealLight = Color(0xFFE4F8F2);
  static const Color peachAmber = Color(0xFFF59352);
  static const Color peachAmberLight = Color(0xFFFFF0E4);
  static const Color roseCoral = Color(0xFFE66B98);
  static const Color cyanSky = Color(0xFF39AEEB);

  // Light Mode Backgrounds & Surfaces
  static const Color skyCanvas = Color(0xFFF4F2FC);
  static const Color pureFrost = Color(0xFFFFFFFF);
  static const Color glassWhite = Color(0xEBFFFFFF);
  static const Color lavenderBorder = Color(0xFFE5E0F5);

  // Dark Mode Backgrounds & Surfaces
  static const Color nightCanvas = Color(0xFF0E1128);
  static const Color nightSurface = Color(0xFF1A1D3D);
  static const Color nightElevated = Color(0xFF232752);
  static const Color nightBorder = Color(0xFF30356A);

  // Splash Twilight Colors
  static const Color twilightTop = Color(0xFF10163E);
  static const Color twilightMid = Color(0xFF2D2569);
  static const Color twilightBottom = Color(0xFF5D4694);

  // Typography
  static const Color deepNavy = Color(0xFF1D1A3B);
  static const Color slateMuted = Color(0xFF6D6A8A);
  static const Color nightText = Color(0xFFF4F2FC);
  static const Color nightMuted = Color(0xFFA7A3C7);

  // Semantic
  static const Color success = Color(0xFF21A67A);
  static const Color error = Color(0xFFE0485A);
  static const Color warning = Color(0xFFF2994A);

  // Feature Card Gradients
  static const List<Color> alarmGradient = [
    Color(0xFF8E6CF8),
    Color(0xFF6342D8),
  ];
  static const List<Color> mediaGradient = [
    Color(0xFF5CA3FB),
    Color(0xFF3D75EC),
  ];
  static const List<Color> expenseGradient = [
    Color(0xFF42D6B3),
    Color(0xFF22B08F),
  ];
  static const List<Color> docsGradient = [
    Color(0xFFFCAD63),
    Color(0xFFF08146),
  ];
  static const List<Color> speedGradient = [
    Color(0xFF4BC4F8),
    Color(0xFF2D8AE6),
  ];
  static const List<Color> notesGradient = [
    Color(0xFFF489B2),
    Color(0xFFD9588A),
  ];
  static const List<Color> remindersGradient = [
    Color(0xFFA283FA),
    Color(0xFF6E4DE8),
  ];
  static const List<Color> primaryCtaGradient = [
    Color(0xFF8462F8),
    Color(0xFF5E3ED4),
  ];

  // Backward-compatible semantic aliases used across existing modules
  static const Color forestGreen = skyViolet;
  static const Color deepGreen = deepNavy;
  static const Color vividGreen = skyVioletLight;
  static const Color paleMint = lavenderMist;
  static const Color terracotta = peachAmber;
  static const Color burntOrange = peachAmber;
  static const Color warmCream = skyCanvas;
  static const Color softIvory = pureFrost;
  static const Color warmSurfaceTint = lavenderSoft;
  static const Color darkText = deepNavy;
  static const Color mutedText = slateMuted;
  static const Color softBorder = lavenderBorder;

  static const Color primary = skyViolet;
  static const Color secondary = skyBlue;
  static const Color accent = peachAmber;
  static const Color background = skyCanvas;
  static const Color surface = pureFrost;
  static const Color primaryText = deepNavy;
  static const Color secondaryText = slateMuted;
  static const Color border = lavenderBorder;
}

/// Illustrated asset paths for Sky Assistant theme visuals.
abstract final class AppAssets {
  static const String appIcon =
      'assets/illustrations/sky_assistant_icon.webp';
  static const String splashTwilightSky =
      'assets/illustrations/splash_twilight_sky.webp';
  static const String destinationMapHero =
      'assets/illustrations/destination_map_hero.webp';
  static const String videoToAudioHero =
      'assets/illustrations/video_to_audio_hero.webp';
  static const String expenseWalletHero =
      'assets/illustrations/expense_wallet_hero.webp';
  static const String docReaderHero =
      'assets/illustrations/doc_reader_hero.webp';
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

/// Convenience adaptive theme colors for custom widgets.
extension SkyThemeX on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  Color get textPrimary =>
      isDarkMode ? AppColors.nightText : AppColors.deepNavy;
  Color get textSecondary =>
      isDarkMode ? AppColors.nightMuted : AppColors.slateMuted;
  Color get cardSurface =>
      isDarkMode ? AppColors.nightSurface : AppColors.pureFrost;
  Color get elevatedSurface =>
      isDarkMode ? AppColors.nightElevated : AppColors.lavenderMist;
  Color get subtleBorder =>
      isDarkMode ? AppColors.nightBorder : AppColors.lavenderBorder;
  Color get accentColor =>
      isDarkMode ? AppColors.skyVioletLight : AppColors.skyViolet;
}

abstract final class AppTheme {
  static ThemeData get light {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.skyViolet,
      onPrimary: Colors.white,
      primaryContainer: AppColors.lavenderMist,
      onPrimaryContainer: AppColors.skyVioletDeep,
      secondary: AppColors.skyBlue,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.skyBlueLight,
      onSecondaryContainer: Color(0xFF1F4E9E),
      tertiary: AppColors.mintTeal,
      onTertiary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: Color(0xFFFDE8EB),
      onErrorContainer: Color(0xFF8E1D2D),
      surface: AppColors.pureFrost,
      onSurface: AppColors.deepNavy,
      onSurfaceVariant: AppColors.slateMuted,
      surfaceContainerLowest: AppColors.pureFrost,
      surfaceContainerLow: AppColors.skyCanvas,
      surfaceContainer: AppColors.pureFrost,
      surfaceContainerHigh: AppColors.lavenderMist,
      surfaceContainerHighest: AppColors.lavenderSoft,
      outline: AppColors.lavenderBorder,
      outlineVariant: AppColors.lavenderBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.skyCanvas,
      textPrimary: AppColors.deepNavy,
      textSecondary: AppColors.slateMuted,
      cardColor: AppColors.glassWhite,
      borderColor: AppColors.lavenderBorder,
      dialogBg: AppColors.pureFrost,
      inputFill: AppColors.pureFrost,
      shadowColor: AppColors.skyVioletDeep.withValues(alpha: 0.08),
      snackBg: AppColors.deepNavy,
    );
  }

  static ThemeData get dark {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.skyVioletLight,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF2F2863),
      onPrimaryContainer: Color(0xFFE7E1FF),
      secondary: AppColors.skyBlue,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF1F3660),
      onSecondaryContainer: Color(0xFFD6E6FF),
      tertiary: AppColors.mintTeal,
      onTertiary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: Color(0xFF4F1B24),
      onErrorContainer: Color(0xFFFFD6DC),
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightText,
      onSurfaceVariant: AppColors.nightMuted,
      surfaceContainerLowest: AppColors.nightCanvas,
      surfaceContainerLow: AppColors.nightSurface,
      surfaceContainer: AppColors.nightSurface,
      surfaceContainerHigh: AppColors.nightElevated,
      surfaceContainerHighest: AppColors.nightBorder,
      outline: AppColors.nightBorder,
      outlineVariant: AppColors.nightBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.nightCanvas,
      textPrimary: AppColors.nightText,
      textSecondary: AppColors.nightMuted,
      cardColor: AppColors.nightSurface,
      borderColor: AppColors.nightBorder,
      dialogBg: AppColors.nightSurface,
      inputFill: AppColors.nightElevated,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      snackBg: AppColors.nightElevated,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required Color textPrimary,
    required Color textSecondary,
    required Color cardColor,
    required Color borderColor,
    required Color dialogBg,
    required Color inputFill,
    required Color shadowColor,
    required Color snackBg,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        headlineSmall: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: TextStyle(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(color: textPrimary, fontSize: 15, height: 1.45),
        bodyMedium: TextStyle(color: textPrimary, fontSize: 14, height: 1.4),
        bodySmall: TextStyle(
          color: textSecondary,
          fontSize: 12.5,
          height: 1.35,
        ),
        labelLarge: TextStyle(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: TextStyle(
          color: textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: isDark ? 0 : 2,
        shadowColor: shadowColor,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: BorderSide(
            color: isDark
                ? borderColor
                : Colors.white.withValues(alpha: 0.95),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.dialogRadius),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        labelStyle: TextStyle(color: textSecondary),
        hintStyle: TextStyle(color: textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.searchRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: Colors.white,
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
          foregroundColor: colorScheme.primary,
          backgroundColor: isDark ? AppColors.nightElevated : AppColors.pureFrost,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? AppColors.nightElevated : AppColors.pureFrost,
        selectedColor: colorScheme.primary.withValues(alpha: 0.16),
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: TextStyle(
          color: textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: isDark ? AppColors.nightElevated : AppColors.pureFrost,
          selectedBackgroundColor: colorScheme.primary,
          selectedForegroundColor: Colors.white,
          foregroundColor: textPrimary,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.primary.withValues(alpha: 0.18),
        thumbColor: colorScheme.primary,
        overlayColor: colorScheme.primary.withValues(alpha: 0.15),
        trackHeight: 5,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colorScheme.primary;
          return borderColor;
        }),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: snackBg,
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
