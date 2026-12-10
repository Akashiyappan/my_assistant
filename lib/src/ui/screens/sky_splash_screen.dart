import 'dart:async';

import 'package:flutter/material.dart';

import '../../platform/journey_controller.dart';
import '../../theme/app_theme.dart';
import 'auth_gate.dart';

/// Branded twilight mountain splash screen matching the Sky Assistant identity.
class SkySplashScreen extends StatefulWidget {
  const SkySplashScreen({super.key, required this.controller});

  final JourneyController controller;

  @override
  State<SkySplashScreen> createState() => _SkySplashScreenState();
}

class _SkySplashScreenState extends State<SkySplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _navTimer = Timer(const Duration(milliseconds: 1450), _goHome);
  }

  void _goHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => AuthGate(controller: widget.controller),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);

    return Scaffold(
      body: GestureDetector(
        onTap: _goHome,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.twilightTop,
                      AppColors.twilightMid,
                      AppColors.twilightBottom,
                    ],
                    stops: [0.0, 0.54, 1.0],
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(painter: _TwilightMountainPainter()),
            ),
            Positioned.fill(
              child: Image.asset(
                AppAssets.splashTwilightSky,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Center(
              child: FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.92, end: 1.0).animate(fade),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 112,
                        height: 112,
                        child: CustomPaint(painter: _SkyEmblemLogoPainter()),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Sky Assistant',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your Smart Travel & Utility Buddy',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.84),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TwilightMountainPainter extends CustomPainter {
  const _TwilightMountainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Twinkling stars in upper sky
    final starPaint = Paint()..color = Colors.white;
    const starOffsets = [
      Offset(0.14, 0.12),
      Offset(0.28, 0.08),
      Offset(0.45, 0.16),
      Offset(0.68, 0.09),
      Offset(0.84, 0.15),
      Offset(0.20, 0.24),
      Offset(0.76, 0.26),
      Offset(0.90, 0.31),
      Offset(0.10, 0.34),
      Offset(0.56, 0.21),
    ];
    for (var i = 0; i < starOffsets.length; i++) {
      final pos = Offset(
        size.width * starOffsets[i].dx,
        size.height * starOffsets[i].dy,
      );
      starPaint.color = Colors.white.withValues(alpha: i.isEven ? 0.55 : 0.30);
      canvas.drawCircle(pos, i % 3 == 0 ? 1.8 : 1.1, starPaint);
    }

    // Soft clouds glow above mountain horizon
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF9E7DF9).withValues(alpha: 0.35),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.5, size.height * 0.65),
          radius: size.width * 0.7,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.65),
      size.width * 0.7,
      glow,
    );

    // Distant twilight mountain range
    final backRange = Path()
      ..moveTo(0, size.height * 0.78)
      ..lineTo(size.width * 0.18, size.height * 0.68)
      ..lineTo(size.width * 0.34, size.height * 0.74)
      ..lineTo(size.width * 0.52, size.height * 0.64)
      ..lineTo(size.width * 0.72, size.height * 0.73)
      ..lineTo(size.width * 0.88, size.height * 0.66)
      ..lineTo(size.width, size.height * 0.74)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      backRange,
      Paint()..color = const Color(0xFF28245B).withValues(alpha: 0.72),
    );

    // Foreground deep indigo mountain silhouette
    final frontRange = Path()
      ..moveTo(0, size.height * 0.84)
      ..lineTo(size.width * 0.25, size.height * 0.76)
      ..lineTo(size.width * 0.44, size.height * 0.83)
      ..lineTo(size.width * 0.66, size.height * 0.74)
      ..lineTo(size.width * 0.84, size.height * 0.81)
      ..lineTo(size.width, size.height * 0.77)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(frontRange, Paint()..color = const Color(0xFF101336));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SkyEmblemLogoPainter extends CustomPainter {
  const _SkyEmblemLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = size.width * 0.34;

    // Soft radial moonlight aura behind the crescent moon
    canvas.drawCircle(
      Offset(cx, cy),
      size.width * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFD6CEFA).withValues(alpha: 0.30),
            const Color(0xFF8C6DF8).withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: size.width * 0.48),
        ),
    );

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-0.48);

    // ~30% crescent with gracefully wrapped tapered horns (no dark sphere circle)
    final outerMoon = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius));
    final shadowCutout = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(radius * 0.42, 0),
          radius: radius * 0.92,
        ),
      );
    final crescent = Path.combine(
      PathOperation.difference,
      outerMoon,
      shadowCutout,
    );

    final moonBounds = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.drawPath(
      crescent,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            Color(0xFFECE7FF),
            Color(0xFFCFC2FA),
          ],
        ).createShader(moonBounds),
    );

    canvas.restore();

    // Subtle tiny distant stars
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.72);
    canvas.drawCircle(Offset(cx - radius * 0.88, cy - radius * 0.58), 1.8, starPaint);
    canvas.drawCircle(
      Offset(cx - radius * 0.52, cy + radius * 0.82),
      1.3,
      Paint()..color = Colors.white.withValues(alpha: 0.48),
    );
    canvas.drawCircle(
      Offset(cx + radius * 0.96, cy - radius * 0.72),
      1.4,
      Paint()..color = const Color(0xFFD6CEFA).withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
