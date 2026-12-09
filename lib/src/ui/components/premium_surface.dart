import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Frosted Sky surface: crisp translucent white in light mode and elevated indigo in dark mode.
class PremiumSurface extends StatelessWidget {
  const PremiumSurface({
    super.key,
    required this.child,
    this.radius = AppSpacing.cardRadius,
    this.padding,
    this.borderColor,
    this.gradientColors,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final List<Color>? gradientColors;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final colors =
        gradientColors ??
        (isDark
            ? const [Color(0xF021244A), Color(0xDE181B38)]
            : const [Color(0xFAFFFFFF), Color(0xECFAF9FF)]);

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color:
                  borderColor ??
                  (isDark
                      ? AppColors.nightBorder
                      : Colors.white.withValues(alpha: 0.96)),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.28)
                    : AppColors.skyVioletDeep.withValues(alpha: 0.08),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
              if (!isDark)
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.8),
                  blurRadius: 1,
                  offset: const Offset(0, -1),
                ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
