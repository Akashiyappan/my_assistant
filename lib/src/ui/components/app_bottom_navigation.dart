import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shared bottom navigation bar with Home, Utilities, Activity, and Settings tabs.
class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.softIvory,
        border: Border(
          top: BorderSide(color: AppColors.softBorder),
        ),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onTap,
        backgroundColor: AppColors.softIvory,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.forestGreen.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: AppColors.mutedText),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.forestGreen),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined, color: AppColors.mutedText),
            selectedIcon:
                Icon(Icons.grid_view_rounded, color: AppColors.forestGreen),
            label: 'Utilities',
          ),
          NavigationDestination(
            icon: Icon(Icons.timeline_outlined, color: AppColors.mutedText),
            selectedIcon:
                Icon(Icons.timeline_rounded, color: AppColors.forestGreen),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined, color: AppColors.mutedText),
            selectedIcon:
                Icon(Icons.settings_rounded, color: AppColors.forestGreen),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
