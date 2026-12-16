import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/domain/sos_message_builder.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryProfileStorage implements SecureStorageService {
  EmergencyProfile stored = const EmergencyProfile();

  @override
  Future<EmergencyProfile> loadProfile() async => stored;

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    stored = profile;
  }
}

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

    test('handles antipodal coordinates in haversineMeters without NaN', () {
      final meters = GeoUtils.haversineMeters(
        startLat: 0.0,
        startLon: 0.0,
        endLat: 0.0,
        endLon: 180.0,
      );
      expect(meters.isNaN, isFalse);
      expect(meters.isFinite, isTrue);
      // Half circumference of Earth (~20,015 km).
      expect(meters, greaterThan(20000000));
      expect(meters, lessThan(20030000));

      final polesKm = GeoUtils.distanceKm(
        startLat: 90.0,
        startLon: 0.0,
        endLat: -90.0,
        endLon: 180.0,
      );
      expect(polesKm.isNaN, isFalse);
      expect(polesKm, closeTo(20015.08, 1.0));
    });

    test('validates coordinate ranges and rejects NaN', () {
      expect(GeoUtils.isValidCoordinate(4.6, -74.08), isTrue);
      expect(GeoUtils.isValidCoordinate(95.0, -74.08), isFalse);
      expect(GeoUtils.isValidCoordinate(double.nan, 0.0), isFalse);
    });

    test('formats sub-kilometer, boundary, and invalid distances safely', () {
      expect(GeoUtils.formatDistance(0.42), '420 m');
      expect(GeoUtils.formatDistance(0.9994), '999 m');
      expect(GeoUtils.formatDistance(0.9999), '1.00 km');
      expect(GeoUtils.formatDistance(2.345), '2.35 km');
      expect(GeoUtils.formatDistance(-1.0), '—');
      expect(GeoUtils.formatDistance(double.nan), '—');
      expect(GeoUtils.formatDistance(double.infinity), '—');
    });
  });

  group('Validators', () {
    test('rejects empty, malformed, and unbalanced phone numbers; accepts long international formats', () {
      expect(Validators.validatePhone(''), isNotNull);
      expect(Validators.validatePhone('123'), isNotNull);
      expect(Validators.validatePhone('abc123456'), isNotNull);
      expect(Validators.validatePhone('((1234567'), isNotNull);
      expect(Validators.validatePhone(')1234567('), isNotNull);
      expect(Validators.validatePhone('123+456789'), isNotNull);
      expect(Validators.validatePhone('+57 300 123 4567'), isNull);
      expect(Validators.validatePhone('+593 (099) 123-4567'), isNull);
      expect(Validators.validatePhone('+1 (800) 555.0199'), isNull);
    });

    test('rejects newlines in validateName and sanitizes single-line text', () {
      expect(Validators.validateName('Ana\nPérez'), isNotNull);
      expect(Validators.validateName('Ana\r\nPérez'), isNotNull);
      expect(Validators.validateName('Ana Pérez'), isNull);
      expect(
        Validators.sanitizeSingleLine('  Ana \r\n  María   Pérez  '),
        'Ana María Pérez',
      );
    });

    test(
      'validates blood type, relationship, and optional medical text lengths',
      () {
        expect(Validators.validateBloodType('O+'), isNull);
        expect(Validators.validateBloodType('No especificado'), isNull);
        expect(Validators.validateBloodType('Z+'), isNotNull);

        expect(Validators.validateRelationship(''), isNull);
        expect(Validators.validateRelationship('Madre'), isNull);
        expect(Validators.validateRelationship('A' * 41), isNotNull);
        expect(Validators.validateRelationship('Madre\nEmergencia'), isNotNull);

        expect(
          Validators.validateOptionalMedicalText(
            'Penicilina',
            maxLength: 140,
            fieldLabel: 'Las alergias',
          ),
          isNull,
        );
        expect(
          Validators.validateOptionalMedicalText(
            'x' * 141,
            maxLength: 140,
            fieldLabel: 'Las alergias',
          ),
          isNotNull,
        );
      },
    );

    test(
      'ProfileController enforces new medical and relationship validations',
      () async {
        final storage = _InMemoryProfileStorage();
        final controller = ProfileController(storage: storage);
        addTearDown(controller.dispose);

        expect(
          await controller.updateMedicalProfile(
            fullName: 'Ana Pérez',
            bloodType: 'INVALID',
            allergies: '',
            medicalNotes: '',
            countdownSeconds: 15,
          ),
          isFalse,
        );
        expect(
          await controller.updateMedicalProfile(
            fullName: 'Ana Pérez',
            bloodType: 'O+',
            allergies: 'a' * 141,
            medicalNotes: '',
            countdownSeconds: 15,
          ),
          isFalse,
        );
        expect(
          await controller.updateMedicalProfile(
            fullName: 'Ana Pérez',
            bloodType: 'O+',
            allergies: 'Penicilina',
            medicalNotes: 'n' * 181,
            countdownSeconds: 15,
          ),
          isFalse,
        );
        expect(
          await controller.addContact(
            name: 'Carlos',
            relationship: 'r' * 41,
            phone: '+593 (099) 123-4567',
          ),
          isNotNull,
        );
        expect(
          await controller.addContact(
            name: 'Carlos  Ruiz',
            relationship: 'Hermano',
            phone: '+593 (099) 123-4567',
          ),
          isNull,
        );
        expect(controller.profile.contacts.single.name, 'Carlos Ruiz');
        expect(controller.profile.contacts.single.phone, '+5930991234567');
      },
    );

    test('masks phone numbers for privacy', () {
      expect(Validators.maskPhone('+573001234567'), '*********4567');
    });
  });

  group('Model serialization & hardening', () {
    test('HealthFacility JSON round-trip preserves all fields', () {
      const original = HealthFacility(
        id: 'way_42',
        name: 'Hospital Metropolitano',
        type: HealthFacilityType.hospital,
        latitude: -0.18065,
        longitude: -78.46784,
        distanceKm: 1.25,
        address: 'Av. Mariana de Jesús',
        phone: '+593 2 399 8000',
        isEmergency24h: true,
      );

      final restored = HealthFacility.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.type, original.type);
      expect(restored.latitude, original.latitude);
      expect(restored.longitude, original.longitude);
      expect(restored.distanceKm, original.distanceKm);
      expect(restored.address, original.address);
      expect(restored.phone, original.phone);
      expect(restored.isEmergency24h, isTrue);
    });

    test('LocationSnapshot JSON round-trip, copyWith, and isStale', () {
      final baseTime = DateTime.utc(2026, 12, 15, 10, 0, 0);
      final original = LocationSnapshot(
        latitude: 4.60971,
        longitude: -74.08175,
        timestamp: baseTime,
        accuracyMeters: 12.5,
        speedMetersPerSecond: 14.2,
        address: 'Bogotá',
        isCached: true,
      );

      final restored = LocationSnapshot.fromJson(original.toJson());
      expect(restored.latitude, original.latitude);
      expect(restored.longitude, original.longitude);
      expect(restored.timestamp, original.timestamp);
      expect(restored.accuracyMeters, original.accuracyMeters);
      expect(restored.speedMetersPerSecond, original.speedMetersPerSecond);
      expect(restored.address, original.address);
      expect(restored.isCached, isTrue);

      final updatedTime = baseTime.add(const Duration(minutes: 2));
      final copied = original.copyWith(
        timestamp: updatedTime,
        accuracyMeters: 5.0,
        speedMetersPerSecond: 0.0,
        isCached: false,
      );
      expect(copied.timestamp, updatedTime);
      expect(copied.accuracyMeters, 5.0);
      expect(copied.speedMetersPerSecond, 0.0);
      expect(copied.isCached, isFalse);

      expect(
        original.isStale(
          const Duration(minutes: 5),
          now: baseTime.add(const Duration(minutes: 4)),
        ),
        isFalse,
      );
      expect(
        original.isStale(
          const Duration(minutes: 5),
          now: baseTime.add(const Duration(minutes: 6)),
        ),
        isTrue,
      );
    });

    test('IncidentRecord validates coordinates, clamps severityScore, and supports optional source', () {
      final invalidCoordRecord = IncidentRecord(
        id: 'inc_1',
        timestamp: DateTime.utc(2026, 12, 15),
        severity: CrashSeverity.critical,
        severityScore: 90,
        peakGForce: 5.0,
        peakAngularVelocity: 4.0,
        outcome: IncidentOutcome.dispatched,
        reason: 'Impacto crítico',
        latitude: 95.0,
        longitude: -74.0,
      );
      expect(invalidCoordRecord.hasLocation, isFalse);

      final nanCoordRecord = IncidentRecord(
        id: 'inc_nan',
        timestamp: DateTime.utc(2026, 12, 15),
        severity: CrashSeverity.low,
        severityScore: 10,
        peakGForce: 1.5,
        peakAngularVelocity: 0.5,
        outcome: IncidentOutcome.warningLogged,
        reason: 'Prueba',
        latitude: double.nan,
        longitude: -74.0,
      );
      expect(nanCoordRecord.hasLocation, isFalse);

      final manual = IncidentRecord(
        id: 'inc_manual',
        timestamp: DateTime.utc(2026, 12, 15, 12, 30),
        severity: CrashSeverity.critical,
        severityScore: 100,
        peakGForce: 1.0,
        peakAngularVelocity: 0.0,
        outcome: IncidentOutcome.dispatched,
        reason: 'SOS manual',
        latitude: 4.61,
        longitude: -74.08,
        source: DetectionSource.manual,
      );
      expect(manual.hasLocation, isTrue);
      final restoredManual = IncidentRecord.fromJson(manual.toJson());
      expect(restoredManual.source, DetectionSource.manual);
      expect(restoredManual.isSimulated, isFalse);

      // Clamping y retrocompatibilidad sin el campo 'source'.
      final legacyOver = IncidentRecord.fromJson(const {
        'id': 'legacy_1',
        'timestamp': '2026-12-15T12:00:00.000Z',
        'severity': 'critical',
        'severityScore': 250,
        'outcome': 'dispatched',
        'reason': 'Simulacro',
        'isSimulated': true,
      });
      expect(legacyOver.severityScore, 100);
      expect(legacyOver.source, DetectionSource.simulated);

      final legacyUnder = IncidentRecord.fromJson(const {
        'id': 'legacy_2',
        'timestamp': '2026-12-15T12:00:00.000Z',
        'severity': 'low',
        'severityScore': -15,
        'outcome': 'warningLogged',
        'reason': 'Leve',
      });
      expect(legacyUnder.severityScore, 0);
      expect(legacyUnder.source, DetectionSource.automatic);
    });

    test('EmergencyProfile accepts Map<Object?, Object?>, sanitizes invalid bloodType, and freezes contacts', () {
      final rawMap = <Object?, Object?>{
        'fullName': 'Sofía León',
        'bloodType': 'X-INVALID',
        'allergies': 'Ninguna',
        'medicalNotes': '',
        'countdownSeconds': 20,
        'preferredSensitivity': SensitivityProfile.bikeMoto.id,
        'contacts': <Object?>[
          <Object?, Object?>{
            'id': 'c1',
            'name': 'Luis',
            'relationship': 'Hermano',
            'phone': '+573001234567',
          },
        ],
      };

      final profile = EmergencyProfile.fromJson(rawMap);
      expect(profile.bloodType, 'No especificado');
      expect(profile.preferredSensitivity, SensitivityProfile.bikeMoto);
      expect(profile.contacts.length, 1);
      expect(
        () => profile.contacts.add(
          const EmergencyContact(
            id: 'c2',
            name: 'Otro',
            relationship: 'Amigo',
            phone: '+573009998877',
          ),
        ),
        throwsUnsupportedError,
      );

      final roundTripped = EmergencyProfile.fromJson(profile.toJson());
      expect(roundTripped.fullName, 'Sofía León');
      expect(roundTripped.bloodType, 'No especificado');
      expect(roundTripped.contacts.single.phone, '+573001234567');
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

    test(
      'still builds actionable SOS message when offline without address',
      () {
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
      },
    );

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
