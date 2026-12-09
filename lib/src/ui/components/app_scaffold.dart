import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shared page scaffold with soft atmospheric lavender sky and subtle mountain layers.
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
    final isDark = context.isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.nightCanvas : AppColors.skyCanvas,
      appBar: appBar,
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [
                          Color(0xFF0E122B),
                          Color(0xFF15183A),
                          Color(0xFF1C1C45),
                        ]
                      : const [
                          Color(0xFFF9F8FE),
                          Color(0xFFF2EFFC),
                          Color(0xFFEBE6FA),
                        ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SkyBackdropPainter(isDark: isDark),
              ),
            ),
          ),
          SafeArea(
            top: appBar == null,
            bottom: bottomNavigationBar == null,
            child: body,
          ),
        ],
      ),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

class _SkyBackdropPainter extends CustomPainter {
  const _SkyBackdropPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Soft top-right atmospheric cloud/mountain glow
    final topGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          (isDark ? AppColors.skyViolet : const Color(0xFFD6CEFA))
              .withValues(alpha: isDark ? 0.20 : 0.42),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.06),
          radius: size.width * 0.55,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.06),
      size.width * 0.55,
      topGlow,
    );

    // Subtle upper-right mountain silhouette
    final upperHill = Path()
      ..moveTo(size.width * 0.35, 0)
      ..lineTo(size.width * 0.62, size.height * 0.08)
      ..lineTo(size.width * 0.78, size.height * 0.04)
      ..lineTo(size.width, size.height * 0.13)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      upperHill,
      Paint()
        ..color = (isDark ? AppColors.skyVioletLight : const Color(0xFFD9D2F7))
            .withValues(alpha: isDark ? 0.08 : 0.28),
    );

    // Subtle distant bottom mountain ridge
    final farRidge = Path()
      ..moveTo(0, size.height * 0.84)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.76,
        size.width * 0.48,
        size.height * 0.83,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.90,
        size.width,
        size.height * 0.79,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      farRidge,
      Paint()
        ..color = (isDark ? AppColors.skyVioletDeep : const Color(0xFFDFD8FA))
            .withValues(alpha: isDark ? 0.16 : 0.35),
    );

    // Foreground soft wave
    final nearRidge = Path()
      ..moveTo(0, size.height * 0.90)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.84,
        size.width * 0.65,
        size.height * 0.91,
      )
      ..quadraticBezierTo(
        size.width * 0.86,
        size.height * 0.95,
        size.width,
        size.height * 0.88,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      nearRidge,
      Paint()
        ..color = (isDark ? const Color(0xFF222554) : const Color(0xFFD3C9F7))
            .withValues(alpha: isDark ? 0.25 : 0.28),
    );
  }

  @override
  bool shouldRepaint(_SkyBackdropPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
