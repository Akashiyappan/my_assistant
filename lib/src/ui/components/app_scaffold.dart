import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shared page scaffold enforcing Warm Cream background and consistent safe layout.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: appBar,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF8EFDE),
                    Color(0xFFF9F7EE),
                    Color(0xFFEAF3E9),
                  ],
                  stops: [0, 0.52, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: -96,
            right: -70,
            child: _AmbientGlow(size: 240, color: AppColors.vividGreen),
          ),
          Positioned(
            bottom: -140,
            left: -90,
            child: _AmbientGlow(size: 300, color: AppColors.terracotta),
          ),
          SafeArea(top: appBar == null, child: body),
        ],
      ),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.025),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 100,
            spreadRadius: 20,
          ),
        ],
      ),
    ),
  );
}
