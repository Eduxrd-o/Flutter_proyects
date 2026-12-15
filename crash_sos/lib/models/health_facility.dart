enum HealthFacilityType {
  hospital('Hospital'),
  clinic('Clínica'),
  doctors('Centro Médico');

  const HealthFacilityType(this.label);

  final String label;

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
}
