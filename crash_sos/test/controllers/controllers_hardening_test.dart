import 'dart:async';

import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:crash_sos/services/alert_feedback_service.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:crash_sos/services/sensor_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedLocationService implements LocationService {
  _DelayedLocationService(this._handlers);
  final List<Future<LocationSnapshot> Function()> _handlers;
  int _idx = 0;

  @override
  Future<LocationSnapshot> getCurrentLocation() {
    final h =
        _handlers[_idx < _handlers.length ? _idx++ : _handlers.length - 1];
    return h();
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class _DelayedHealthApi implements NearbyHealthApiService {
  _DelayedHealthApi(this._handlers);
  final List<Future<List<HealthFacility>> Function()> _handlers;
  int _idx = 0;

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) {
    final h =
        _handlers[_idx < _handlers.length ? _idx++ : _handlers.length - 1];
    return h();
  }
}

class _FailingGeocoding implements GeocodingApiService {
  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    throw const NetworkFailure('Nominatim down');
  }
}

class _NoOpDispatch implements SosDispatchService {
  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> placeCall(String phoneNumber) async {}

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {}

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {}
}

class _ControlledHistoryStorage implements HistoryStorageService {
  _ControlledHistoryStorage({
    this.loadHandler,
    this.saveHandler,
    this.clearHandler,
  });

  final Future<List<IncidentRecord>> Function()? loadHandler;
  final Future<void> Function(List<IncidentRecord>)? saveHandler;
  final Future<void> Function()? clearHandler;

  List<IncidentRecord> saved = const [];

  @override
  Future<List<IncidentRecord>> loadIncidents() =>
      loadHandler?.call() ?? Future.value(saved);

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    if (saveHandler != null) {
      await saveHandler!(incidents);
      return;
    }
    saved = List<IncidentRecord>.from(incidents);
  }

  @override
  Future<void> clearIncidents() async {
    if (clearHandler != null) {
      await clearHandler!();
      return;
    }
    saved = const [];
  }
}

class _ControlledProfileStorage implements SecureStorageService {
  _ControlledProfileStorage({
    EmergencyProfile initial = const EmergencyProfile(),
    this.loadHandler,
  }) : current = initial;

  EmergencyProfile current;
  final Future<EmergencyProfile> Function()? loadHandler;

  @override
  Future<EmergencyProfile> loadProfile() =>
      loadHandler?.call() ?? Future.value(current);

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    current = profile;
  }
}

class _NoOpSensorService implements SensorService {
  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() => const Stream.empty();
}

class _FakeFlutterSecureStorage extends FlutterSecureStorage {
  _FakeFlutterSecureStorage({this.throwOnRead = false}) : super();

  final bool throwOnRead;
  final Map<String, String> store = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnRead) {
      throw Exception('Keystore decryption failed');
    }
    return store[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      store.remove(key);
    } else {
      store[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    store.remove(key);
  }
}

IncidentRecord _makeIncident(String id, {String reason = 'test'}) {
  return IncidentRecord(
    id: id,
    timestamp: DateTime(2026, 12, 15, 12, 0),
    severity: CrashSeverity.critical,
    severityScore: 80,
    peakGForce: 4.5,
    peakAngularVelocity: 3.0,
    outcome: IncidentOutcome.dispatched,
    reason: reason,
  );
}

void main() {
  group('NearbyHealthController concurrency', () {
    test(
      'discards stale refresh response when a newer refresh completes first',
      () async {
        final firstHealthCompleter = Completer<List<HealthFacility>>();
        final secondHealthCompleter = Completer<List<HealthFacility>>();

        final controller = NearbyHealthController(
          locationService: _DelayedLocationService([
            () async => LocationSnapshot(
              latitude: 4.61,
              longitude: -74.08,
              timestamp: DateTime(2026, 12, 15, 12, 0),
            ),
            () async => LocationSnapshot(
              latitude: 6.24,
              longitude: -75.58,
              timestamp: DateTime(2026, 12, 15, 12, 1),
            ),
          ]),
          geocodingService: _FailingGeocoding(),
          healthApiService: _DelayedHealthApi([
            () => firstHealthCompleter.future,
            () => secondHealthCompleter.future,
          ]),
          dispatchService: _NoOpDispatch(),
        );
        addTearDown(controller.dispose);

        final firstRefresh = controller.refresh();
        await Future<void>.delayed(Duration.zero);
        final secondRefresh = controller.refresh();
        await Future<void>.delayed(Duration.zero);

        secondHealthCompleter.complete(const [
          HealthFacility(
            id: 'new',
            name: 'Hospital Nuevo',
            type: HealthFacilityType.hospital,
            latitude: 6.24,
            longitude: -75.58,
            distanceKm: 0.2,
          ),
        ]);
        await secondRefresh;

        expect(controller.allFacilities.single.name, 'Hospital Nuevo');

        // Respuesta tardía del primer refresh NO debe sobrescribir la segunda.
        firstHealthCompleter.complete(const [
          HealthFacility(
            id: 'old',
            name: 'Hospital Viejo',
            type: HealthFacilityType.hospital,
            latitude: 4.61,
            longitude: -74.08,
            distanceKm: 0.5,
          ),
        ]);
        await firstRefresh;

        expect(controller.allFacilities.single.name, 'Hospital Nuevo');
        expect(controller.state, NearbyLoadState.loaded);
      },
    );
  });

  group('HistoryController concurrency & error handling', () {
    test('merges newly recorded incident when load finishes later without duplicates', () async {
      final loadCompleter = Completer<List<IncidentRecord>>();
      final storage = _ControlledHistoryStorage(
        loadHandler: () => loadCompleter.future,
      );
      final controller = HistoryController(storage: storage);
      addTearDown(controller.dispose);

      final loadFuture = controller.load();
      await controller.recordIncident(
        _makeIncident('inc-new', reason: 'nuevo'),
      );
      await controller.upsertIncident(
        _makeIncident('inc-old', reason: 'actualizado'),
      );

      loadCompleter.complete([
        _makeIncident('inc-old', reason: 'viejo'),
        _makeIncident('inc-disk', reason: 'disco'),
      ]);
      await loadFuture;

      expect(controller.incidents.map((e) => e.id).toList(), [
        'inc-old',
        'inc-new',
        'inc-disk',
      ]);
      expect(
        controller.incidents.firstWhere((e) => e.id == 'inc-old').reason,
        'actualizado',
      );
      expect(controller.error, isNull);
    });

    test('exposes error instead of throwing on storage failures', () async {
      final storage = _ControlledHistoryStorage(
        loadHandler: () async => throw const StorageFailure('Fallo lectura'),
        saveHandler: (_) async => throw const StorageFailure('Fallo escritura'),
        clearHandler: () async => throw const StorageFailure('Fallo limpieza'),
      );
      final controller = HistoryController(storage: storage);
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.error, 'Fallo lectura');

      await controller.recordIncident(_makeIncident('1'));
      expect(controller.error, 'Fallo escritura');

      await controller.clearAll();
      expect(controller.error, 'Fallo limpieza');
    });
  });

  group('ProfileController concurrency & SensitivityProfile persistence', () {
    test('late initial load does not overwrite user-saved changes and serializes concurrent persists', () async {
      final loadCompleter = Completer<EmergencyProfile>();
      final storage = _ControlledProfileStorage(
        loadHandler: () => loadCompleter.future,
      );
      final controller = ProfileController(storage: storage);
      addTearDown(controller.dispose);

      final loadFuture = controller.load();

      // Dos guardados concurrentes distintos se serializan sin pisarse entre sí.
      final f1 = controller.updateMedicalProfile(
        fullName: 'Ana Pérez',
        bloodType: 'O+',
        allergies: 'Ninguna',
        medicalNotes: '',
        countdownSeconds: 20,
      );
      final f2 = controller.updateSensitivityProfile(
        SensitivityProfile.personalFall,
      );
      final results = await Future.wait([f1, f2]);
      expect(results, [true, true]);

      // Ahora termina load() tardío con datos antiguos: NO debe sobrescribir.
      loadCompleter.complete(
        const EmergencyProfile(
          fullName: 'Nombre Viejo',
          preferredSensitivity: SensitivityProfile.car,
        ),
      );
      await loadFuture;

      expect(controller.profile.fullName, 'Ana Pérez');
      expect(
        controller.profile.preferredSensitivity,
        SensitivityProfile.personalFall,
      );
    });

    test('EmergencyProfile JSON round-trip & backward compatibility and MonitorController sync', () async {
      // Retrocompatibilidad: JSON sin preferredSensitivity usa SensitivityProfile.car.
      final legacy = EmergencyProfile.fromJson(const {
        'fullName': 'Carlos',
        'countdownSeconds': 15,
      });
      expect(legacy.preferredSensitivity, SensitivityProfile.car);

      final roundTripped = EmergencyProfile.fromJson(
        legacy
            .copyWith(preferredSensitivity: SensitivityProfile.bikeMoto)
            .toJson(),
      );
      expect(roundTripped.preferredSensitivity, SensitivityProfile.bikeMoto);

      // Sincronización entre MonitorController y ProfileController al reiniciar.
      final sharedStorage = _ControlledProfileStorage();
      final profileCtrl1 = ProfileController(storage: sharedStorage);
      await profileCtrl1.load();
      final historyCtrl = HistoryController(
        storage: _ControlledHistoryStorage(),
      );

      final monitor1 = MonitorController(
        sensorService: _NoOpSensorService(),
        locationService: _DelayedLocationService([]),
        geocodingService: _FailingGeocoding(),
        healthApiService: _DelayedHealthApi([]),
        dispatchService: _NoOpDispatch(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileCtrl1,
        historyController: historyCtrl,
      );
      addTearDown(monitor1.dispose);
      addTearDown(profileCtrl1.dispose);
      addTearDown(historyCtrl.dispose);

      expect(monitor1.sensitivityProfile, SensitivityProfile.car);
      monitor1.setSensitivityProfile(SensitivityProfile.personalFall);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        sharedStorage.current.preferredSensitivity,
        SensitivityProfile.personalFall,
      );

      // Simula reinicio con un nuevo ProfileController + MonitorController.
      final profileCtrl2 = ProfileController(storage: sharedStorage);
      final monitor2 = MonitorController(
        sensorService: _NoOpSensorService(),
        locationService: _DelayedLocationService([]),
        geocodingService: _FailingGeocoding(),
        healthApiService: _DelayedHealthApi([]),
        dispatchService: _NoOpDispatch(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileCtrl2,
        historyController: historyCtrl,
      );
      addTearDown(monitor2.dispose);
      addTearDown(profileCtrl2.dispose);

      await profileCtrl2.load();
      expect(monitor2.sensitivityProfile, SensitivityProfile.personalFall);
    });
  });

  group('Secure storage services', () {
    test('FlutterSecureProfileStorage returns default on empty and throws StorageFailure on Keystore error', () async {
      final emptyStorage = _FakeFlutterSecureStorage();
      final service = FlutterSecureProfileStorage(storage: emptyStorage);
      final profile = await service.loadProfile();
      expect(profile.fullName, isEmpty);
      expect(profile.preferredSensitivity, SensitivityProfile.car);

      final failingService = FlutterSecureProfileStorage(
        storage: _FakeFlutterSecureStorage(throwOnRead: true),
      );
      await expectLater(
        failingService.loadProfile(),
        throwsA(isA<StorageFailure>()),
      );
    });

    test(
      'SecureHistoryStorage saves, loads and clears encrypted incidents',
      () async {
        final fake = _FakeFlutterSecureStorage();
        final storage = SecureHistoryStorage(storage: fake);

        expect(await storage.loadIncidents(), isEmpty);

        await storage.saveIncidents([
          _makeIncident('sec-1', reason: 'Clínica España'),
        ]);
        final loaded = await storage.loadIncidents();
        expect(loaded, hasLength(1));
        expect(loaded.first.id, 'sec-1');
        expect(loaded.first.reason, 'Clínica España');

        await storage.clearIncidents();
        expect(await storage.loadIncidents(), isEmpty);
      },
    );
  });
}
