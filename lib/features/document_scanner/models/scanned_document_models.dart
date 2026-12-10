import 'dart:ui';

/// Supported offline document enhancement filters.
enum ScanFilter {
  original('Original', 'Natural capture colors'),
  bw('B&W', 'Crisp black & white text'),
  grayscale('Grayscale', 'Clean monochrome tones'),
  enhanced('Enhanced', 'Brightened paper & sharp contrast');

  const ScanFilter(this.label, this.description);

  final String label;
  final String description;

  static ScanFilter fromName(String? name) =>
      values.where((f) => f.name == name).firstOrNull ?? ScanFilter.original;
}

/// Normalized (0.0..1.0) four-corner quadrilateral representing document bounds.
class ScanQuad {
  const ScanQuad({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  static const ScanQuad full = ScanQuad(
    topLeft: Offset(0, 0),
    topRight: Offset(1, 0),
    bottomRight: Offset(1, 1),
    bottomLeft: Offset(0, 1),
  );

  final Offset topLeft;
  final Offset topRight;
  final Offset bottomRight;
  final Offset bottomLeft;

  bool get isFullFrame =>
      (topLeft.dx).abs() < 0.01 &&
      (topLeft.dy).abs() < 0.01 &&
      (topRight.dx - 1).abs() < 0.01 &&
      (topRight.dy).abs() < 0.01 &&
      (bottomRight.dx - 1).abs() < 0.01 &&
      (bottomRight.dy - 1).abs() < 0.01 &&
      (bottomLeft.dx).abs() < 0.01 &&
      (bottomLeft.dy - 1).abs() < 0.01;

  ScanQuad copyWith({
    Offset? topLeft,
    Offset? topRight,
    Offset? bottomRight,
    Offset? bottomLeft,
  }) {
    return ScanQuad(
      topLeft: _clampOffset(topLeft ?? this.topLeft),
      topRight: _clampOffset(topRight ?? this.topRight),
      bottomRight: _clampOffset(bottomRight ?? this.bottomRight),
      bottomLeft: _clampOffset(bottomLeft ?? this.bottomLeft),
    );
  }

  static Offset _clampOffset(Offset p) =>
      Offset(p.dx.clamp(0.0, 1.0), p.dy.clamp(0.0, 1.0));

  Map<String, dynamic> toJson() => {
    'tl': [topLeft.dx, topLeft.dy],
    'tr': [topRight.dx, topRight.dy],
    'br': [bottomRight.dx, bottomRight.dy],
    'bl': [bottomLeft.dx, bottomLeft.dy],
  };

  static ScanQuad? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    Offset? parsePoint(dynamic raw) {
      if (raw is List && raw.length >= 2) {
        final x = (raw[0] as num?)?.toDouble();
        final y = (raw[1] as num?)?.toDouble();
        if (x != null && y != null) {
          return _clampOffset(Offset(x, y));
        }
      }
      return null;
    }

    final tl = parsePoint(json['tl']);
    final tr = parsePoint(json['tr']);
    final br = parsePoint(json['br']);
    final bl = parsePoint(json['bl']);
    if (tl == null || tr == null || br == null || bl == null) return null;
    return ScanQuad(
      topLeft: tl,
      topRight: tr,
      bottomRight: br,
      bottomLeft: bl,
    );
  }
}

/// A single scanned page preserving its original image alongside processed output.
class ScannedPage {
  const ScannedPage({
    required this.id,
    required this.originalPath,
    required this.processedPath,
    this.filter = ScanFilter.original,
    this.rotationDegrees = 0,
    this.cropQuad,
  });

  final String id;
  final String originalPath;
  final String processedPath;
  final ScanFilter filter;
  final int rotationDegrees;
  final ScanQuad? cropQuad;

  ScannedPage copyWith({
    String? id,
    String? originalPath,
    String? processedPath,
    ScanFilter? filter,
    int? rotationDegrees,
    ScanQuad? cropQuad,
    bool clearCropQuad = false,
  }) {
    return ScannedPage(
      id: id ?? this.id,
      originalPath: originalPath ?? this.originalPath,
      processedPath: processedPath ?? this.processedPath,
      filter: filter ?? this.filter,
      rotationDegrees: rotationDegrees ?? this.rotationDegrees,
      cropQuad: clearCropQuad ? null : (cropQuad ?? this.cropQuad),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'originalPath': originalPath,
    'processedPath': processedPath,
    'filter': filter.name,
    'rotationDegrees': rotationDegrees,
    if (cropQuad != null) 'cropQuad': cropQuad!.toJson(),
  };

  static ScannedPage fromJson(Map<String, dynamic> json) => ScannedPage(
    id: json['id'] as String,
    originalPath: json['originalPath'] as String,
    processedPath: json['processedPath'] as String,
    filter: ScanFilter.fromName(json['filter'] as String?),
    rotationDegrees: ((json['rotationDegrees'] as num?)?.toInt() ?? 0) % 360,
    cropQuad: ScanQuad.fromJson(json['cropQuad'] as Map<String, dynamic>?),
  );
}

/// Multi-page scanned document persisted offline on the device.
class ScannedDocument {
  const ScannedDocument({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.pages,
    this.pdfPath,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ScannedPage> pages;
  final String? pdfPath;

  int get pageCount => pages.length;

  ScannedDocument copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<ScannedPage>? pages,
    String? pdfPath,
    bool clearPdfPath = false,
  }) {
    return ScannedDocument(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      pages: pages ?? this.pages,
      pdfPath: clearPdfPath ? null : (pdfPath ?? this.pdfPath),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'pages': pages.map((p) => p.toJson()).toList(),
    if (pdfPath != null) 'pdfPath': pdfPath,
  };

  static ScannedDocument fromJson(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();
    return ScannedDocument(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Scanned Document',
      createdAt: created,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? created,
      pages: ((json['pages'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ScannedPage.fromJson)
          .toList(),
      pdfPath: json['pdfPath'] as String?,
    );
  }
}
