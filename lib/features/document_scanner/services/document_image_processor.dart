import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/scanned_document_models.dart';

/// Offline pure-Dart image processor for automatic edge detection,
/// 4-corner perspective cropping, rotation, and document filters.
class DocumentImageProcessor {
  const DocumentImageProcessor({this.useIsolate = true});

  final bool useIsolate;

  /// Automatically estimates normalized document corners from an image file.
  Future<ScanQuad> detectDocumentEdges(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    if (!useIsolate) return _detectEdgesIsolate(bytes);
    return compute(_detectEdgesIsolate, bytes);
  }

  /// Applies perspective crop, rotation, and filter to [sourcePath], writing
  /// the resulting JPEG to [outputPath].
  Future<String> processPage({
    required String sourcePath,
    required String outputPath,
    required ScanFilter filter,
    int rotationDegrees = 0,
    ScanQuad? cropQuad,
  }) async {
    final bytes = await File(sourcePath).readAsBytes();
    final args = _ProcessArgs(
      bytes: bytes,
      filterName: filter.name,
      rotationDegrees: rotationDegrees,
      tlX: cropQuad?.topLeft.dx,
      tlY: cropQuad?.topLeft.dy,
      trX: cropQuad?.topRight.dx,
      trY: cropQuad?.topRight.dy,
      brX: cropQuad?.bottomRight.dx,
      brY: cropQuad?.bottomRight.dy,
      blX: cropQuad?.bottomLeft.dx,
      blY: cropQuad?.bottomLeft.dy,
    );
    final processed = useIsolate
        ? await compute(_processPageIsolate, args)
        : _processPageIsolate(args);
    final outFile = File(outputPath);
    await outFile.parent.create(recursive: true);
    await outFile.writeAsBytes(processed, flush: true);
    return outputPath;
  }
}

class _ProcessArgs {
  const _ProcessArgs({
    required this.bytes,
    required this.filterName,
    required this.rotationDegrees,
    this.tlX,
    this.tlY,
    this.trX,
    this.trY,
    this.brX,
    this.brY,
    this.blX,
    this.blY,
  });

  final Uint8List bytes;
  final String filterName;
  final int rotationDegrees;
  final double? tlX;
  final double? tlY;
  final double? trX;
  final double? trY;
  final double? brX;
  final double? brY;
  final double? blX;
  final double? blY;
}

ScanQuad _detectEdgesIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return ScanQuad.full;
  final oriented = img.bakeOrientation(decoded);

  const maxDim = 220;
  final resized = oriented.width >= oriented.height
      ? img.copyResize(oriented, width: math.min(maxDim, oriented.width))
      : img.copyResize(oriented, height: math.min(maxDim, oriented.height));

  final gray = img.grayscale(resized);
  final edges = img.sobel(gray);

  final w = edges.width;
  final h = edges.height;
  if (w < 20 || h < 20) return ScanQuad.full;

  final rowEnergy = List<double>.filled(h, 0);
  final colEnergy = List<double>.filled(w, 0);

  for (var y = 2; y < h - 2; y++) {
    for (var x = 2; x < w - 2; x++) {
      final lum = edges.getPixel(x, y).r.toDouble();
      rowEnergy[y] += lum;
      colEnergy[x] += lum;
    }
  }

  final avgRow = rowEnergy.reduce((a, b) => a + b) / h;
  final avgCol = colEnergy.reduce((a, b) => a + b) / w;

  // Locate outer strong edge transitions away from outer 2% noise border.
  var top = (h * 0.04).round();
  for (var y = (h * 0.02).round(); y < (h * 0.42).round(); y++) {
    if (rowEnergy[y] > avgRow * 1.35) {
      top = y;
      break;
    }
  }

  var bottom = (h * 0.96).round();
  for (var y = (h * 0.98).round(); y > (h * 0.58).round(); y--) {
    if (rowEnergy[y] > avgRow * 1.35) {
      bottom = y;
      break;
    }
  }

  var left = (w * 0.04).round();
  for (var x = (w * 0.02).round(); x < (w * 0.42).round(); x++) {
    if (colEnergy[x] > avgCol * 1.35) {
      left = x;
      break;
    }
  }

  var right = (w * 0.96).round();
  for (var x = (w * 0.98).round(); x > (w * 0.58).round(); x--) {
    if (colEnergy[x] > avgCol * 1.35) {
      right = x;
      break;
    }
  }

  final nLeft = (left / w).clamp(0.02, 0.35);
  final nRight = (right / w).clamp(0.65, 0.98);
  final nTop = (top / h).clamp(0.02, 0.35);
  final nBottom = (bottom / h).clamp(0.65, 0.98);

  if (nRight - nLeft < 0.35 || nBottom - nTop < 0.35) {
    return const ScanQuad(
      topLeft: Offset(0.05, 0.05),
      topRight: Offset(0.95, 0.05),
      bottomRight: Offset(0.95, 0.95),
      bottomLeft: Offset(0.05, 0.95),
    );
  }

  return ScanQuad(
    topLeft: Offset(nLeft, nTop),
    topRight: Offset(nRight, nTop),
    bottomRight: Offset(nRight, nBottom),
    bottomLeft: Offset(nLeft, nBottom),
  );
}

Uint8List _processPageIsolate(_ProcessArgs args) {
  final decoded = img.decodeImage(args.bytes);
  if (decoded == null) {
    throw const FormatException('Could not decode scanned image.');
  }

  var working = img.bakeOrientation(decoded);

  // Cap huge camera images cleanly while keeping crisp print resolution.
  const maxLongEdge = 2200;
  if (working.width > maxLongEdge || working.height > maxLongEdge) {
    working = working.width >= working.height
        ? img.copyResize(working, width: maxLongEdge)
        : img.copyResize(working, height: maxLongEdge);
  }

  if (args.tlX != null &&
      args.tlY != null &&
      args.trX != null &&
      args.trY != null &&
      args.brX != null &&
      args.brY != null &&
      args.blX != null &&
      args.blY != null) {
    final quad = ScanQuad(
      topLeft: Offset(args.tlX!, args.tlY!),
      topRight: Offset(args.trX!, args.trY!),
      bottomRight: Offset(args.brX!, args.brY!),
      bottomLeft: Offset(args.blX!, args.blY!),
    );
    if (!quad.isFullFrame) {
      final w = (working.width - 1).toDouble();
      final h = (working.height - 1).toDouble();
      final tl = img.Point(quad.topLeft.dx * w, quad.topLeft.dy * h);
      final tr = img.Point(quad.topRight.dx * w, quad.topRight.dy * h);
      final br = img.Point(quad.bottomRight.dx * w, quad.bottomRight.dy * h);
      final bl = img.Point(quad.bottomLeft.dx * w, quad.bottomLeft.dy * h);

      double dist(img.Point a, img.Point b) =>
          math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

      final outWidth = math
          .max(dist(tl, tr), dist(bl, br))
          .round()
          .clamp(120, maxLongEdge);
      final outHeight = math
          .max(dist(tl, bl), dist(tr, br))
          .round()
          .clamp(120, maxLongEdge);

      working = img.copyRectify(
        working,
        topLeft: tl,
        topRight: tr,
        bottomLeft: bl,
        bottomRight: br,
        interpolation: img.Interpolation.linear,
        toImage: img.Image(width: outWidth, height: outHeight),
      );
    }
  }

  final angle = args.rotationDegrees % 360;
  if (angle != 0) {
    working = img.copyRotate(working, angle: angle);
  }

  final filter = ScanFilter.fromName(args.filterName);
  switch (filter) {
    case ScanFilter.original:
      break;
    case ScanFilter.grayscale:
      working = img.grayscale(working);
      working = img.contrast(working, contrast: 118);
      break;
    case ScanFilter.bw:
      working = img.grayscale(working);
      working = img.contrast(working, contrast: 158);
      working = img.luminanceThreshold(working, threshold: 0.54);
      break;
    case ScanFilter.enhanced:
      working = img.adjustColor(
        working,
        brightness: 1.07,
        contrast: 1.28,
        saturation: 1.12,
      );
      break;
  }

  return Uint8List.fromList(img.encodeJpg(working, quality: 90));
}
