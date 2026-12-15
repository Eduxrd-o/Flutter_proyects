import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/domain/sos_message_builder.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoUtils', () {
    test('calculates Haversine distance accurately', () {
      // Plaza de Bolívar a Parque Simón Bolívar (Bogotá) ~6.5 km
      final km = GeoUtils.distanceKm(
        startLat: 4.5981,
        startLon: -74.0758,
        endLat: 4.6580,
        endLon: -74.0937,
      );
      expect(km, greaterThan(6.0));
      expect(km, lessThan(7.5));
    });

    test('validates coordinate ranges and rejects NaN', () {
      expect(GeoUtils.isValidCoordinate(4.6, -74.08), isTrue);
      expect(GeoUtils.isValidCoordinate(95.0, -74.08), isFalse);
      expect(GeoUtils.isValidCoordinate(double.nan, 0.0), isFalse);
    });

    test('formats sub-kilometer distances in meters', () {
      expect(GeoUtils.formatDistance(0.42), '420 m');
      expect(GeoUtils.formatDistance(2.345), '2.35 km');
    });
  });

  group('Validators', () {
    test('rejects empty and malformed phone numbers', () {
      expect(Validators.validatePhone(''), isNotNull);
      expect(Validators.validatePhone('123'), isNotNull);
      expect(Validators.validatePhone('abc123456'), isNotNull);
      expect(Validators.validatePhone('+57 300 123 4567'), isNull);
    });

    test('masks phone numbers for privacy', () {
      expect(Validators.maskPhone('+573001234567'), '*********4567');
    });
  });

  group('SosMessageBuilder', () {
    test('includes location, hospital, and medical info when available', () {
      final msg = SosMessageBuilder.build(
        profile: const EmergencyProfile(
          fullName: 'Carlos Ruiz',
          bloodType: 'O+',
          allergies: 'Penicilina',
        ),
        assessment: CrashAssessment(
          severityScore: 88,
          severity: CrashSeverity.critical,
          peakGForce: 4.9,
          peakAngularVelocity: 5.1,
          postImpactStillness: true,
          isFalsePositiveFiltered: false,
          reason: 'Impacto crítico.',
          timestamp: DateTime(2026, 12, 14),
        ),
        location: LocationSnapshot(
          latitude: 4.60971,
          longitude: -74.08175,
          address: 'Av. Jiménez 10, Bogotá',
          timestamp: DateTime(2026, 12, 14),
        ),
        nearestHospital: const HealthFacility(
          id: 'node_1',
          name: 'Hospital San José',
          type: HealthFacilityType.hospital,
          latitude: 4.607,
          longitude: -74.085,
          distanceKm: 0.55,
        ),
      );

      expect(msg, contains('Carlos Ruiz'));
      expect(msg, contains('CRÍTICO'));
      expect(msg, contains('Av. Jiménez 10, Bogotá'));
      expect(msg, contains('Hospital San José'));
      expect(msg, contains('Sangre: O+'));
      expect(msg, contains('Penicilina'));
      expect(msg, contains('google.com/maps'));
    });

    test('still builds actionable SOS message when offline without address', () {
      final msg = SosMessageBuilder.build(
        profile: const EmergencyProfile(fullName: 'Ana Gómez'),
        location: LocationSnapshot(
          latitude: 4.61,
          longitude: -74.08,
          timestamp: DateTime(2026, 12, 14),
        ),
      );

      expect(msg, contains('Ana Gómez'));
      expect(msg, contains('4.61000, -74.08000'));
    });

    test('formats manual SOS without false G-force telemetry and includes timestamp/accuracy/cache', () {
      final msg = SosMessageBuilder.build(
        profile: const EmergencyProfile(fullName: 'Luis Pérez'),
        assessment: CrashAssessment(
          severityScore: 100,
          severity: CrashSeverity.critical,
          peakGForce: 1.0,
          peakAngularVelocity: 0.0,
          postImpactStillness: false,
          isFalsePositiveFiltered: false,
          reason: 'Alerta SOS activada manualmente por el usuario.',
          timestamp: DateTime(2026, 12, 15, 14, 5),
          source: DetectionSource.manual,
        ),
        location: LocationSnapshot(
          latitude: 4.61,
          longitude: -74.08,
          accuracyMeters: 18.4,
          isCached: true,
          timestamp: DateTime(2026, 12, 15, 14, 4),
        ),
      );

      expect(msg, contains('Evento: Alerta SOS activada manualmente.'));
      expect(msg, isNot(contains('CRÍTICO')));
      expect(msg, contains('Fecha/Hora: 2026-12-15 14:05'));
      expect(msg, contains('±18 m'));
      expect(msg, contains('(última ubicación en caché)'));
      expect(msg, contains('google.com/maps'));
    });

    test('omits broken Maps link when coordinates are invalid', () {
      final msg = SosMessageBuilder.build(
        profile: const EmergencyProfile(fullName: 'Ana Gómez'),
        location: LocationSnapshot(
          latitude: double.nan,
          longitude: -74.08,
          timestamp: DateTime(2026, 12, 15),
        ),
      );

      expect(msg, contains('Ubicación GPS: No disponible'));
      expect(msg, isNot(contains('google.com/maps')));
    });
  });
}
