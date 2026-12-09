import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'premium_surface.dart';

/// Compact rounded card displaying an active utility, history entry, or status item.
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
    this.accentOverride,
  });

  final String title;
  final String statusText;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool isAlert;
  final bool useTerracotta;
  final Color? accentOverride;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = isAlert
        ? AppColors.error
        : accentOverride ??
              (useTerracotta ? AppColors.peachAmber : context.accentColor);

    return PremiumSurface(
      borderColor: isAlert
          ? AppColors.error.withValues(alpha: 0.55)
          : context.subtleBorder,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: context.textPrimary,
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
                              : context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ] else if (onTap != null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
