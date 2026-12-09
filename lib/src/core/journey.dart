class Destination {
  const Destination({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  factory Destination.fromJson(Map<String, dynamic> json) => Destination(
    name: json['name'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
  );

  final String name;
  final double latitude;
  final double longitude;

  /// Parses `"12.9716, 77.5946"`, the format map apps copy to the clipboard.
  static ({double latitude, double longitude})? parseCoordinates(String text) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final latitude = double.tryParse(parts[0].trim());
    final longitude = double.tryParse(parts[1].trim());
    if (latitude == null || longitude == null) return null;
    // Negated comparisons also reject NaN.
    if (!(latitude.abs() <= 90) || !(longitude.abs() <= 180)) return null;
    return (latitude: latitude, longitude: longitude);
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };
}

enum JourneyStatus { active, ringing }

/// The active journey. Persisted after every change so that it survives the
/// process being killed.
class Journey {
  const Journey({
    required this.id,
    required this.destination,
    this.status = JourneyStatus.active,
    this.lastDistanceMeters,
    this.lastCheckAt,
    this.nextCheckAt,
    this.failures = 0,
    this.impreciseHits = 0,
    this.problem,
    this.alarmRadiusMeters = 5000,
  });

  factory Journey.start(
    Destination destination,
    DateTime now, {
    double alarmRadiusMeters = 5000,
  }) => Journey(
    id: '${now.microsecondsSinceEpoch}',
    destination: destination,
    alarmRadiusMeters: alarmRadiusMeters,
  );

  factory Journey.fromJson(Map<String, dynamic> json) => Journey(
    id: json['id'] as String,
    destination: Destination.fromJson(
      json['destination'] as Map<String, dynamic>,
    ),
    status: JourneyStatus.values.byName(json['status'] as String),
    lastDistanceMeters: (json['lastDistanceMeters'] as num?)?.toDouble(),
    lastCheckAt: _date(json['lastCheckAt']),
    nextCheckAt: _date(json['nextCheckAt']),
    failures: json['failures'] as int,
    impreciseHits: json['impreciseHits'] as int,
    problem: json['problem'] as String?,
    alarmRadiusMeters: (json['alarmRadiusMeters'] as num?)?.toDouble() ?? 5000,
  );

  final String id;
  final Destination destination;
  final JourneyStatus status;

  /// Distance from the last trusted fix.
  final double? lastDistanceMeters;
  final DateTime? lastCheckAt;
  final DateTime? nextCheckAt;

  /// Consecutive checks that produced no trusted fix.
  final int failures;
  final int impreciseHits;

  /// User facing description of why the last check failed.
  final String? problem;
  final double alarmRadiusMeters;

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);

  /// `nextCheckAt` and `problem` are replaced, not merged: they describe only
  /// the latest check.
  Journey afterCheck({
    required DateTime now,
    JourneyStatus? status,
    double? distanceMeters,
    DateTime? nextCheckAt,
    required int failures,
    required int impreciseHits,
    String? problem,
    double? alarmRadiusMeters,
  }) => Journey(
    id: id,
    destination: destination,
    status: status ?? this.status,
    lastDistanceMeters: distanceMeters ?? lastDistanceMeters,
    lastCheckAt: now,
    nextCheckAt: nextCheckAt,
    failures: failures,
    impreciseHits: impreciseHits,
    problem: problem,
    alarmRadiusMeters: alarmRadiusMeters ?? this.alarmRadiusMeters,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'destination': destination.toJson(),
    'status': status.name,
    'lastDistanceMeters': lastDistanceMeters,
    'lastCheckAt': lastCheckAt?.toIso8601String(),
    'nextCheckAt': nextCheckAt?.toIso8601String(),
    'failures': failures,
    'impreciseHits': impreciseHits,
    'problem': problem,
    'alarmRadiusMeters': alarmRadiusMeters,
  };
}
