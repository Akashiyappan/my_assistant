import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'premium_surface.dart';

/// Rounded Sky search bar for filtering utilities or jumping to Destination Alarm.
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    required this.controller,
    this.hintText = 'What do you need today?',
    this.onChanged,
    this.prefixIcon = Icons.search_rounded,
    this.onQuickAction,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final IconData prefixIcon;
  final VoidCallback? onQuickAction;

  @override
  Widget build(BuildContext context) {
    return PremiumSurface(
      radius: AppSpacing.searchRadius,
      borderColor: context.subtleBorder,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return TextField(
            controller: controller,
            onChanged: onChanged,
            style: TextStyle(color: context.textPrimary, fontSize: 14.5),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(color: context.textSecondary),
              prefixIcon: Icon(
                prefixIcon,
                color: context.accentColor,
                size: 22,
              ),
              suffixIcon: value.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear',
                      onPressed: () {
                        controller.clear();
                        onChanged?.call('');
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: context.textSecondary,
                        size: 20,
                      ),
                    )
                  : (onQuickAction == null
                        ? null
                        : IconButton(
                            tooltip: 'Open Destination Alarm',
                            onPressed: onQuickAction,
                            icon: Icon(
                              Icons.chevron_right_rounded,
                              color: context.textSecondary,
                              size: 22,
                            ),
                          )),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 14,
              ),
            ),
          );
        },
      ),
    );
  }
}
