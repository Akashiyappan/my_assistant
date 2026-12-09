import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';

class SpeedometerScreen extends ConsumerStatefulWidget {
  const SpeedometerScreen({super.key});

  @override
  ConsumerState<SpeedometerScreen> createState() => _SpeedometerScreenState();
}

class _SpeedometerScreenState extends ConsumerState<SpeedometerScreen> {
  StreamSubscription<Position>? _positionSubscription;
  Position? _position;
  String? _problem;
  bool _mph = false;
  bool _starting = true;

  @override
  void initState() {
    super.initState();
    unawaited(_startTracking());
  }

  Future<void> _startTracking() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    if (!mounted) return;
    setState(() {
      _starting = true;
      _problem = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _setProblem('Turn on device location to use the GPS speedometer.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _setProblem(
          permission == LocationPermission.deniedForever
              ? 'Location is blocked for this app. Enable it in Android settings.'
              : 'Location permission is needed to read GPS speed.',
        );
        return;
      }

      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 1,
            ),
          ).listen(
            (position) {
              if (!mounted) return;
              setState(() {
                _position = position;
                _starting = false;
                _problem = null;
              });
            },
            onError: (Object error) =>
                _setProblem('GPS could not provide a reading.'),
          );
      if (mounted) setState(() => _starting = false);
    } catch (_) {
      _setProblem('Location could not be started. Check device permissions.');
    }
  }

  void _setProblem(String message) {
    if (!mounted) return;
    setState(() {
      _problem = message;
      _starting = false;
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metersPerSecond = _position?.speed ?? 0;
    final speed = math.max(0.0, metersPerSecond) * (_mph ? 2.236936 : 3.6);
    final unit = _mph ? 'mph' : 'km/h';
    final accuracy = _position?.accuracy;

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const AppHeader(
            title: 'GPS Speedometer',
            subtitle: 'Live speed from your device location',
            showBackButton: true,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('km/h')),
                      ButtonSegment(value: true, label: Text('mph')),
                    ],
                    selected: {_mph},
                    onSelectionChanged: (selection) =>
                        setState(() => _mph = selection.first),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 230,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _SpeedGaugePainter(
                              speed: speed,
                              maxSpeed: 160,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 93,
                          child: Column(
                            children: [
                              Text(
                                speed.toStringAsFixed(0),
                                style: const TextStyle(
                                  color: AppColors.deepGreen,
                                  fontSize: 50,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                unit,
                                style: const TextStyle(
                                  color: AppColors.mutedText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_starting) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 8),
                    const Text('Waiting for GPS…'),
                  ] else if (_problem != null) ...[
                    Text(
                      _problem!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _startTracking,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.gps_fixed_rounded, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          accuracy == null
                              ? 'GPS signal acquired'
                              : 'GPS accuracy ±${accuracy.toStringAsFixed(0)} m',
                        ),
                      ],
                    ),
                    if (accuracy != null && accuracy > 35)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Move to an open area for a stronger GPS signal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.mutedText),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const StatusCard(
            title: 'GPS reading',
            statusText: 'Speed is calculated from location updates while this screen is open. GPS may be less accurate indoors.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }
}

class _SpeedGaugePainter extends CustomPainter {
  const _SpeedGaugePainter({required this.speed, required this.maxSpeed});

  final double speed;
  final double maxSpeed;

  @override
  void paint(Canvas canvas, Size size) {
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    final center = Offset(size.width / 2, size.height * 0.84);
    final radius = math.min(size.width * 0.39, size.height * 0.76);
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..color = AppColors.softBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );
    final fraction = (speed / maxSpeed).clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      start,
      sweep * fraction,
      false,
      Paint()
        ..color = AppColors.forestGreen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );

    for (var tick = 0; tick <= 16; tick++) {
      final angle = start + sweep * tick / 16;
      final outer = Offset(
        center.dx + math.cos(angle) * (radius + 16),
        center.dy + math.sin(angle) * (radius + 16),
      );
      final inner = Offset(
        center.dx + math.cos(angle) * (radius - (tick % 4 == 0 ? 9 : 5)),
        center.dy + math.sin(angle) * (radius - (tick % 4 == 0 ? 9 : 5)),
      );
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = AppColors.mutedText
          ..strokeWidth = tick % 4 == 0 ? 2 : 1,
      );
    }

    final needleAngle = start + sweep * fraction;
    final needle = Offset(
      center.dx + math.cos(needleAngle) * (radius - 20),
      center.dy + math.sin(needleAngle) * (radius - 20),
    );
    canvas.drawLine(
      center,
      needle,
      Paint()
        ..color = AppColors.burntOrange
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 7, Paint()..color = AppColors.burntOrange);
  }

  @override
  bool shouldRepaint(_SpeedGaugePainter oldDelegate) =>
      oldDelegate.speed != speed || oldDelegate.maxSpeed != maxSpeed;
}
