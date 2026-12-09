import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'premium_surface.dart';

/// Compact rounded card displaying an active utility or status item.
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.title,
    required this.statusText,
    required this.icon,
    this.onTap,
    this.trailing,
    this.isAlert = false,
    this.useTerracotta = false,
  });

  final String title;
  final String statusText;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool isAlert;
  final bool useTerracotta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = isAlert
        ? AppColors.error
        : useTerracotta
        ? AppColors.burntOrange
        : AppColors.forestGreen;

    return PremiumSurface(
      borderColor: isAlert
          ? AppColors.error.withValues(alpha: 0.6)
          : AppColors.softBorder.withValues(alpha: 0.8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(
                      AppSpacing.iconBoxRadius,
                    ),
                  ),
                  child: Icon(icon, color: accentColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.darkText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isAlert
                              ? AppColors.error
                              : AppColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ] else if (onTap != null)
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.mutedText,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
