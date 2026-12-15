enum HealthFacilityType {
  hospital('Hospital'),
  clinic('Clínica'),
  doctors('Centro Médico');

  const HealthFacilityType(this.label);

  final String label;

  static HealthFacilityType fromName(String? name) {
    return HealthFacilityType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => HealthFacilityType.doctors,
    );
  }

  static HealthFacilityType fromOsmAmenity(String? amenity) {
    switch (amenity?.toLowerCase()) {
      case 'hospital':
        return HealthFacilityType.hospital;
      case 'clinic':
        return HealthFacilityType.clinic;
      default:
        return HealthFacilityType.doctors;
    }
  }
}

class HealthFacility {
  const HealthFacility({
    required this.id,
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.address,
    this.phone,
    this.isEmergency24h = false,
  });

  final String id;
  final String name;
  final HealthFacilityType type;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final String? address;
  final String? phone;
  final bool isEmergency24h;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'latitude': latitude,
        'longitude': longitude,
        'distanceKm': distanceKm,
        'address': address,
        'phone': phone,
        'isEmergency24h': isEmergency24h,
      };

  factory HealthFacility.fromJson(Map<String, dynamic> json) {
    return HealthFacility(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      type: HealthFacilityType.fromName(json['type'] as String?),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0.0,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      isEmergency24h: (json['isEmergency24h'] as bool?) ?? false,
    );
  }
}
