import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/models/location_snapshot.dart';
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
import 'package:flutter_test/flutter_test.dart';

class _NoOpSensorService implements SensorService {
  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() => const Stream.empty();
}

class _SpyLocationService implements LocationService {
  bool appSettingsResult = true;
  bool locationSettingsResult = true;
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;

  @override
  Future<LocationSnapshot> getCurrentLocation() async => LocationSnapshot(
        latitude: 4.61,
        longitude: -74.08,
        timestamp: DateTime(2026, 12, 16, 10, 0),
      );

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async {
    appSettingsCalls++;
    return appSettingsResult;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsCalls++;
    return locationSettingsResult;
  }
}

class _StubGeocodingService implements GeocodingApiService {
  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async =>
      'Calle 26 # 10-15';
}

class _StubHealthApiService implements NearbyHealthApiService {
  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async =>
      const [];
}

class _MemoryProfileStorage implements SecureStorageService {
  _MemoryProfileStorage(this._profile);
  EmergencyProfile _profile;

  @override
  Future<EmergencyProfile> loadProfile() async => _profile;

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    _profile = profile;
  }
}

class _MemoryHistoryStorage implements HistoryStorageService {
  List<IncidentRecord> items = [];

  @override
  Future<void> clearIncidents() async => items = [];

  @override
  Future<List<IncidentRecord>> loadIncidents() async => items;

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    items = List<IncidentRecord>.from(incidents);
  }
}

class _SpyDispatchService implements SosDispatchService {
  final List<String> smsTargets = [];
  final List<String> whatsAppTargets = [];
  final List<String> callTargets = [];

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> placeCall(String phoneNumber) async {
    callTargets.add(phoneNumber);
  }

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    smsTargets.add(phoneNumber);
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    whatsAppTargets.add(phoneNumber);
  }
}

const _configuredProfile = EmergencyProfile(
  fullName: 'Sofía Castro',
  countdownSeconds: 15,
  contacts: [
    EmergencyContact(
      id: 'c-1',
      name: 'Diego',
      relationship: 'Hermano',
      phone: '+573001112233',
    ),
  ],
);

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  Future<({
    MonitorController monitor,
    HistoryController history,
    _SpyDispatchService dispatch,
    _SpyLocationService location,
  })> buildMonitor({
    EmergencyProfile profile = _configuredProfile,
  }) async {
    final profileController = ProfileController(
      storage: _MemoryProfileStorage(profile),
    );
    await profileController.load();
    final history = HistoryController(storage: _MemoryHistoryStorage());
    await history.load();
    final dispatch = _SpyDispatchService();
    final location = _SpyLocationService();

    final monitor = MonitorController(
      sensorService: _NoOpSensorService(),
      locationService: location,
      geocodingService: _StubGeocodingService(),
      healthApiService: _StubHealthApiService(),
      dispatchService: dispatch,
      alertFeedbackService: const NoOpAlertFeedbackService(),
      profileController: profileController,
      historyController: history,
    );
    addTearDown(() {
      monitor.dispose();
      profileController.dispose();
      history.dispose();
    });

    return (
      monitor: monitor,
      history: history,
      dispatch: dispatch,
      location: location,
    );
  }

  group('MonitorController moderate warning flow', () {
    test('dismissModerateWarning clears warning and records warningLogged', () async {
      final setup = await buildMonitor();

      setup.monitor.simulateModerateFall();
      await _flush();

      expect(setup.monitor.hasActiveAlert, isFalse);
      expect(setup.monitor.pendingModerateWarning, isNotNull);
      expect(
        setup.monitor.pendingModerateWarning!.severity,
        CrashSeverity.moderate,
      );
      expect(setup.history.incidents, hasLength(1));
      expect(
        setup.history.incidents.single.outcome,
        IncidentOutcome.warningLogged,
      );

      setup.monitor.dismissModerateWarning();

      expect(setup.monitor.pendingModerateWarning, isNull);
      expect(setup.monitor.hasActiveAlert, isFalse);
      expect(
        setup.monitor.lastStatusFeedback,
        'Confirmaste que te encuentras bien.',
      );
    });

    test('escalateModerateWarningToSos clears warning and starts SOS alert flow', () async {
      final setup = await buildMonitor();

      setup.monitor.simulateModerateFall();
      await _flush();

      final warning = setup.monitor.pendingModerateWarning;
      expect(warning, isNotNull);

      setup.monitor.escalateModerateWarningToSos();

      expect(setup.monitor.pendingModerateWarning, isNull);
      expect(setup.monitor.hasActiveAlert, isTrue);
      expect(setup.monitor.activeAssessment, same(warning));
      expect(setup.monitor.remainingSeconds, 15);
    });
  });

  group('MonitorController multi-channel dispatch & settings delegation', () {
    test(
      'successful WhatsApp and phone call dispatches log IncidentOutcome.dispatched only once per alert session',
      () async {
        final setup = await buildMonitor();

        setup.monitor.triggerManualSos();
        await _flush();

        final waErr = await setup.monitor.dispatchWhatsAppNow();
        expect(waErr, isNull);
        expect(setup.monitor.hasDispatchError, isFalse);
        expect(
          setup.monitor.dispatchStatusMessage,
          'Mensaje de WhatsApp preparado para Diego.',
        );
        expect(setup.dispatch.whatsAppTargets, ['+573001112233']);
        expect(setup.history.incidents, hasLength(1));
        expect(
          setup.history.incidents.single.outcome,
          IncidentOutcome.dispatched,
        );

        // Segundo canal (llamada) y tercer canal (SMS) en la misma sesión SOS:
        // ejecutan el canal pero NO duplican el registro en el historial.
        final callErr = await setup.monitor.dispatchCallNow();
        expect(callErr, isNull);
        expect(setup.monitor.hasDispatchError, isFalse);
        expect(
          setup.monitor.dispatchStatusMessage,
          'Marcador abierto para llamar a Diego.',
        );
        expect(setup.dispatch.callTargets, ['+573001112233']);

        final smsErr = await setup.monitor.dispatchSmsNow();
        expect(smsErr, isNull);
        expect(setup.dispatch.smsTargets, ['+573001112233']);

        expect(setup.history.incidents, hasLength(1));
        expect(
          setup.history.incidents.single.outcome,
          IncidentOutcome.dispatched,
        );
      },
    );

    test(
      'dispatchWhatsAppNow without contacts on manual SOS returns guidance and skips dispatch',
      () async {
        final setup = await buildMonitor(
          profile: const EmergencyProfile(fullName: 'Sin Contactos'),
        );

        setup.monitor.triggerManualSos();
        final err = await setup.monitor.dispatchWhatsAppNow();

        expect(err, contains('Configura al menos un contacto'));
        expect(setup.monitor.hasDispatchError, isTrue);
        expect(setup.dispatch.whatsAppTargets, isEmpty);
        expect(setup.history.incidents, isEmpty);
      },
    );

    test(
      'openAppSettings and openLocationSettings delegate to LocationService',
      () async {
        final setup = await buildMonitor();

        setup.location.appSettingsResult = true;
        setup.location.locationSettingsResult = false;

        expect(await setup.monitor.openAppSettings(), isTrue);
        expect(await setup.monitor.openLocationSettings(), isFalse);
        expect(setup.location.appSettingsCalls, 1);
        expect(setup.location.locationSettingsCalls, 1);
      },
    );
  });
}
