import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shared top header with optional leading icon badge, title, subtitle, back button, and trailing action.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.onBack,
    this.leadingIcon,
    this.leadingColor,
    this.trailingIcon,
    this.onTrailingTap,
    this.trailingTooltip,
    this.extraTrailing,
  });

  final String title;
  final String? subtitle;
  final bool showBackButton;
  final VoidCallback? onBack;
  final IconData? leadingIcon;
  final Color? leadingColor;
  final IconData? trailingIcon;
  final VoidCallback? onTrailingTap;
  final String? trailingTooltip;
  final Widget? extraTrailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = leadingColor ?? context.accentColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showBackButton) ...[
                _HeaderIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Back',
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
              ],
              if (leadingIcon != null) ...[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(leadingIcon, color: accent, size: 21),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: context.textPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              if (extraTrailing != null) ...[
                const SizedBox(width: 8),
                extraTrailing!,
              ],
              if (trailingIcon != null && onTrailingTap != null) ...[
                const SizedBox(width: 8),
                _HeaderIconButton(
                  icon: trailingIcon!,
                  tooltip: trailingTooltip ?? 'Action',
                  onTap: onTrailingTap!,
                ),
              ],
            ],
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Tooltip(
      message: tooltip,
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.nightSurface.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.nightBorder : AppColors.lavenderBorder,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.25)
                  : AppColors.skyVioletDeep.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(icon, color: context.accentColor, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}
