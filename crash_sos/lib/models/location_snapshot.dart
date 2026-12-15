class LocationSnapshot {
  const LocationSnapshot({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.accuracyMeters,
    this.speedMetersPerSecond,
    this.address,
    this.isCached = false,
  });

  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double? accuracyMeters;
  final double? speedMetersPerSecond;
  final String? address;
  final bool isCached;

  String get coordinatesText =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  bool isStale(Duration maxAge, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    return reference.difference(timestamp) > maxAge;
  }

  LocationSnapshot copyWith({
    double? latitude,
    double? longitude,
    DateTime? timestamp,
    double? accuracyMeters,
    double? speedMetersPerSecond,
    String? address,
    bool? isCached,
  }) {
    return LocationSnapshot(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timestamp: timestamp ?? this.timestamp,
      accuracyMeters: accuracyMeters ?? this.accuracyMeters,
      speedMetersPerSecond: speedMetersPerSecond ?? this.speedMetersPerSecond,
      address: address ?? this.address,
      isCached: isCached ?? this.isCached,
    );
  }

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': timestamp.toIso8601String(),
        'accuracyMeters': accuracyMeters,
        'speedMetersPerSecond': speedMetersPerSecond,
        'address': address,
        'isCached': isCached,
      };

  factory LocationSnapshot.fromJson(Map<String, dynamic> json) {
    return LocationSnapshot(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      timestamp: DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
      accuracyMeters: (json['accuracyMeters'] as num?)?.toDouble(),
      speedMetersPerSecond: (json['speedMetersPerSecond'] as num?)?.toDouble(),
      address: json['address'] as String?,
      isCached: (json['isCached'] as bool?) ?? false,
    );
  }
}
