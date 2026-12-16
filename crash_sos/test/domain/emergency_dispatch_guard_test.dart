import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/domain/emergency_dispatch_guard.dart';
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

class _StubSensorService implements SensorService {
  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() => const Stream.empty();
}

class _StubLocationService implements LocationService {
  @override
  Future<LocationSnapshot> getCurrentLocation() async => LocationSnapshot(
    latitude: 4.61,
    longitude: -74.08,
    accuracyMeters: 12,
    timestamp: DateTime(2026, 12, 15, 10, 30),
  );

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class _StubGeocodingService implements GeocodingApiService {
  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async => 'Calle 10 # 5-20';
}

class _StubHealthApiService implements NearbyHealthApiService {
  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async => const [];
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
  _SpyDispatchService({this.failureToThrow});

  final AppFailure? failureToThrow;
  final List<String> smsCalls = [];
  final List<String> whatsAppCalls = [];
  final List<String> phoneCalls = [];

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> placeCall(String phoneNumber) async {
    phoneCalls.add(phoneNumber);
    if (failureToThrow != null) throw failureToThrow!;
  }

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    smsCalls.add(phoneNumber);
    if (failureToThrow != null) throw failureToThrow!;
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    whatsAppCalls.add(phoneNumber);
    if (failureToThrow != null) throw failureToThrow!;
  }
}

void main() {
  group('EmergencyDispatchGuard', () {
    const guard = EmergencyDispatchGuard();

    test('always activates safe dry-run in simulated mode, blocking 911 and real sends', () {
      for (final emergency in ['911', '112', '123', '999']) {
        final callDecision = guard.evaluate(
          targetPhone: emergency,
          source: DetectionSource.simulated,
          channel: EmergencyDispatchGuard.channelCall,
        );
        expect(callDecision.allowExternalDispatch, isFalse);
        expect(callDecision.isDryRun, isTrue);
        expect(callDecision.isEmergencyNumber, isTrue);
        expect(callDecision.message, contains(emergency));
      }

      final smsDecision = guard.evaluate(
        targetPhone: '+573001112233',
        source: DetectionSource.simulated,
        channel: EmergencyDispatchGuard.channelSms,
      );
      expect(smsDecision.allowExternalDispatch, isFalse);
      expect(smsDecision.isDryRun, isTrue);
      expect(smsDecision.isEmergencyNumber, isFalse);
    });

    test(
      'allows only assisted dialer for emergency numbers in real alerts',
      () {
        final callDecision = guard.evaluate(
          targetPhone: '911',
          source: DetectionSource.manual,
          channel: EmergencyDispatchGuard.channelCall,
        );
        expect(callDecision.allowExternalDispatch, isTrue);
        expect(callDecision.isDryRun, isFalse);
        expect(callDecision.isEmergencyNumber, isTrue);

        final smsDecision = guard.evaluate(
          targetPhone: '911',
          source: DetectionSource.automatic,
          channel: EmergencyDispatchGuard.channelSms,
        );
        expect(smsDecision.allowExternalDispatch, isFalse);
        expect(smsDecision.isDryRun, isFalse);
        expect(smsDecision.isEmergencyNumber, isTrue);
      },
    );

    test('allows external dispatch to personal contacts in real alerts', () {
      final decision = guard.evaluate(
        targetPhone: '+573001112233',
        source: DetectionSource.automatic,
        channel: EmergencyDispatchGuard.channelSms,
      );
      expect(decision.allowExternalDispatch, isTrue);
      expect(decision.isDryRun, isFalse);
      expect(decision.isEmergencyNumber, isFalse);
    });
  });

  group('MonitorController dispatch guardrails and manual SOS', () {
    Future<
      ({
        MonitorController monitor,
        _SpyDispatchService dispatchSpy,
        HistoryController history,
      })
    >
    createController({
      EmergencyProfile profile = const EmergencyProfile(countdownSeconds: 1),
      AppFailure? dispatchFailure,
    }) async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(profile),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();
      final dispatchSpy = _SpyDispatchService(failureToThrow: dispatchFailure);

      final monitor = MonitorController(
        sensorService: _StubSensorService(),
        locationService: _StubLocationService(),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: dispatchSpy,
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      return (
        monitor: monitor,
        dispatchSpy: dispatchSpy,
        history: historyController,
      );
    }

    test('simulated critical impact never invokes real SMS, WhatsApp, or 911 calls', () async {
      final setup = await createController();
      addTearDown(setup.monitor.dispose);

      setup.monitor.simulateCriticalImpact();
      expect(setup.monitor.hasActiveAlert, isTrue);
      expect(setup.monitor.activeAssessment?.source, DetectionSource.simulated);

      expect(await setup.monitor.dispatchSmsNow(), isNull);
      expect(await setup.monitor.dispatchWhatsAppNow(), isNull);
      expect(await setup.monitor.dispatchCallNow(), isNull);

      expect(setup.dispatchSpy.smsCalls, isEmpty);
      expect(setup.dispatchSpy.whatsAppCalls, isEmpty);
      expect(setup.dispatchSpy.phoneCalls, isEmpty);
      expect(setup.monitor.dispatchStatusMessage, contains('Simulacro seguro'));
      expect(setup.history.incidents, hasLength(1));
      expect(setup.history.incidents.first.isSimulated, isTrue);
    });

    test(
      'manual SOS uses DetectionSource.manual and builds manual event message',
      () async {
        final setup = await createController(
          profile: const EmergencyProfile(
            fullName: 'Carlos Ruiz',
            countdownSeconds: 10,
            contacts: [
              EmergencyContact(
                id: 'c1',
                name: 'Laura',
                relationship: 'Hermana',
                phone: '+573001112233',
              ),
            ],
          ),
        );
        addTearDown(setup.monitor.dispose);

        setup.monitor.triggerManualSos();
        expect(setup.monitor.activeAssessment?.source, DetectionSource.manual);
        expect(
          setup.monitor.currentSosMessage,
          contains('Evento: Alerta SOS activada manualmente.'),
        );
        expect(setup.monitor.currentSosMessage, isNot(contains('CRÍTICO')));
      },
    );

    test('real alert expiration without contact opens assisted 911 dialer and surfaces failures', () async {
      final setup = await createController(
        profile: const EmergencyProfile(countdownSeconds: 1),
        dispatchFailure: const DispatchFailure('Sin marcador disponible.'),
      );
      addTearDown(setup.monitor.dispose);

      setup.monitor.triggerManualSos();
      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(setup.monitor.alertCountdownExpired, isTrue);
      expect(setup.dispatchSpy.phoneCalls, ['911']);
      expect(setup.monitor.hasDispatchError, isTrue);
      expect(setup.monitor.dispatchStatusMessage, 'Sin marcador disponible.');
    });

    test('real alert expiration with primary contact sends SMS and surfaces AppFailure', () async {
      final setup = await createController(
        profile: const EmergencyProfile(
          fullName: 'Carlos Ruiz',
          countdownSeconds: 1,
          contacts: [
            EmergencyContact(
              id: 'c1',
              name: 'Laura',
              relationship: 'Hermana',
              phone: '+573001112233',
            ),
          ],
        ),
        dispatchFailure: const DispatchFailure('Sin app SMS configurada.'),
      );
      addTearDown(setup.monitor.dispose);

      setup.monitor.triggerManualSos();
      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(setup.monitor.alertCountdownExpired, isTrue);
      expect(setup.dispatchSpy.smsCalls, ['+573001112233']);
      expect(setup.monitor.hasDispatchError, isTrue);
      expect(setup.monitor.dispatchStatusMessage, 'Sin app SMS configurada.');
    });
  });
}
