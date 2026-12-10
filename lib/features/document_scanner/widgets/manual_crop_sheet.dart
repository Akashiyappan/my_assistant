import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../models/scanned_document_models.dart';
import '../services/document_image_processor.dart';

/// Interactive 4-corner auto & manual document crop screen.
class ManualCropScreen extends StatefulWidget {
  const ManualCropScreen({
    super.key,
    required this.imagePath,
    required this.initialQuad,
    required this.processor,
  });

  final String imagePath;
  final ScanQuad? initialQuad;
  final DocumentImageProcessor processor;

  @override
  State<ManualCropScreen> createState() => _ManualCropScreenState();
}

enum _CornerHandle { topLeft, topRight, bottomRight, bottomLeft }

class _ManualCropScreenState extends State<ManualCropScreen> {
  late ScanQuad _quad = widget.initialQuad ?? ScanQuad.full;
  double _imageAspectRatio = 3 / 4;
  bool _detecting = false;
  _CornerHandle? _activeCorner;

  @override
  void initState() {
    super.initState();
    _resolveImageSize();
  }

  Future<void> _resolveImageSize() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      final w = frame.image.width.toDouble();
      final h = frame.image.height.toDouble();
      if (w > 0 && h > 0) {
        setState(() => _imageAspectRatio = w / h);
      }
      frame.image.dispose();
    } catch (_) {}
  }

  Future<void> _autoDetect() async {
    setState(() => _detecting = true);
    try {
      final detected = await widget.processor.detectDocumentEdges(
        widget.imagePath,
      );
      if (mounted) {
        setState(() => _quad = detected);
      }
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  void _updateCorner(_CornerHandle corner, Offset delta, Size boxSize) {
    final dx = delta.dx / boxSize.width;
    final dy = delta.dy / boxSize.height;
    setState(() {
      _quad = switch (corner) {
        _CornerHandle.topLeft => _quad.copyWith(
          topLeft: Offset(
            (_quad.topLeft.dx + dx).clamp(0.0, _quad.topRight.dx - 0.1),
            (_quad.topLeft.dy + dy).clamp(0.0, _quad.bottomLeft.dy - 0.1),
          ),
        ),
        _CornerHandle.topRight => _quad.copyWith(
          topRight: Offset(
            (_quad.topRight.dx + dx).clamp(_quad.topLeft.dx + 0.1, 1.0),
            (_quad.topRight.dy + dy).clamp(0.0, _quad.bottomRight.dy - 0.1),
          ),
        ),
        _CornerHandle.bottomRight => _quad.copyWith(
          bottomRight: Offset(
            (_quad.bottomRight.dx + dx).clamp(_quad.bottomLeft.dx + 0.1, 1.0),
            (_quad.bottomRight.dy + dy).clamp(_quad.topRight.dy + 0.1, 1.0),
          ),
        ),
        _CornerHandle.bottomLeft => _quad.copyWith(
          bottomLeft: Offset(
            (_quad.bottomLeft.dx + dx).clamp(0.0, _quad.bottomRight.dx - 0.1),
            (_quad.bottomLeft.dy + dy).clamp(_quad.topLeft.dy + 0.1, 1.0),
          ),
        ),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppHeader(
              title: 'Crop Document',
              subtitle: 'Drag the 4 corners or tap Auto Detect.',
              leadingIcon: Icons.crop_rounded,
              showBackButton: true,
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: _imageAspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boxSize = constraints.biggest;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.file(
                                File(widget.imagePath),
                                fit: BoxFit.fill,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _CropOverlayPainter(
                                  quad: _quad,
                                  accent: context.accentColor,
                                ),
                              ),
                            ),
                          ),
                          _buildHandle(
                            _CornerHandle.topLeft,
                            _quad.topLeft,
                            boxSize,
                          ),
                          _buildHandle(
                            _CornerHandle.topRight,
                            _quad.topRight,
                            boxSize,
                          ),
                          _buildHandle(
                            _CornerHandle.bottomRight,
                            _quad.bottomRight,
                            boxSize,
                          ),
                          _buildHandle(
                            _CornerHandle.bottomLeft,
                            _quad.bottomLeft,
                            boxSize,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: _detecting ? 'Detecting…' : 'Auto Detect',
                    icon: Icons.auto_fix_high_rounded,
                    onPressed: _detecting ? null : _autoDetect,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: 'Reset',
                    icon: Icons.fullscreen_rounded,
                    onPressed: () => setState(() => _quad = ScanQuad.full),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Apply Crop',
              icon: Icons.check_rounded,
              onPressed: () => Navigator.of(context).pop(_quad),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHandle(
    _CornerHandle corner,
    Offset normalized,
    Size boxSize,
  ) {
    const hitSize = 44.0;
    final active = _activeCorner == corner;
    final left = normalized.dx * boxSize.width - hitSize / 2;
    final top = normalized.dy * boxSize.height - hitSize / 2;

    return Positioned(
      left: left,
      top: top,
      width: hitSize,
      height: hitSize,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) => setState(() => _activeCorner = corner),
        onPanUpdate: (details) => _updateCorner(corner, details.delta, boxSize),
        onPanEnd: (_) => setState(() => _activeCorner = null),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: active ? 26 : 22,
            height: active ? 26 : 22,
            decoration: BoxDecoration(
              color: active ? context.accentColor : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? Colors.white : context.accentColor,
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter({required this.quad, required this.accent});

  final ScanQuad quad;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    Offset toPx(Offset p) => Offset(p.dx * size.width, p.dy * size.height);

    final tl = toPx(quad.topLeft);
    final tr = toPx(quad.topRight);
    final br = toPx(quad.bottomRight);
    final bl = toPx(quad.bottomLeft);

    final quadPath = Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();

    final outer = Path()..addRect(Offset.zero & size);
    final scrim = Path.combine(PathOperation.difference, outer, quadPath);

    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    canvas.drawPath(
      quadPath,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_CropOverlayPainter oldDelegate) =>
      oldDelegate.quad != quad || oldDelegate.accent != accent;
}
