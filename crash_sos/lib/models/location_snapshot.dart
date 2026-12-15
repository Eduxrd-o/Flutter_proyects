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

  LocationSnapshot copyWith({
    String? address,
    bool? isCached,
  }) {
    return LocationSnapshot(
      latitude: latitude,
      longitude: longitude,
      timestamp: timestamp,
      accuracyMeters: accuracyMeters,
      speedMetersPerSecond: speedMetersPerSecond,
      address: address ?? this.address,
      isCached: isCached ?? this.isCached,
    );
  }
}
