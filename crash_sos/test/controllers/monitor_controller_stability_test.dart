import 'dart:async';

import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/domain/crash_detection_engine.dart';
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

class _ImmediateSyncErrorStream extends Stream<SensorSample> {
  _ImmediateSyncErrorStream(this.error);

  final Object error;

  @override
  StreamSubscription<SensorSample> listen(
    void Function(SensorSample event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    if (onError is void Function(Object, StackTrace)) {
      onError(error, StackTrace.current);
    } else if (onError is void Function(Object)) {
      onError(error);
    }
    return const Stream<SensorSample>.empty().listen(null);
  }
}

class _ConfigurableSensorService implements SensorService {
  _ConfigurableSensorService({
    required this.streamFactory,
    ValueNotifier<bool>? gyroscopeNotifier,
  }) : _gyroscopeNotifier = gyroscopeNotifier ?? ValueNotifier<bool>(true);

  final Stream<SensorSample> Function() streamFactory;
  final ValueNotifier<bool> _gyroscopeNotifier;

  @override
  bool get gyroscopeAvailable => _gyroscopeNotifier.value;

  @override
  ValueListenable<bool> get gyroscopeAvailability => _gyroscopeNotifier;

  @override
  Stream<SensorSample> watchSensors() => streamFactory();
}

class _QueuedLocationService implements LocationService {
  _QueuedLocationService(this._handlers, {this.streamFactory});

  final List<Future<LocationSnapshot> Function()> _handlers;
  final Stream<LocationSnapshot> Function()? streamFactory;
  int _index = 0;

  @override
  Future<LocationSnapshot> getCurrentLocation() {
    final handler =
        _handlers[_index < _handlers.length ? _index++ : _handlers.length - 1];
    return handler();
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() =>
      streamFactory?.call() ?? const Stream.empty();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class _StubGeocodingService implements GeocodingApiService {
  _StubGeocodingService({this.address = 'Av. Principal #10-20'});

  final String? address;

  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async => address;
}

class _StubHealthApiService implements NearbyHealthApiService {
  _StubHealthApiService({this.facilities = const []});

  final List<HealthFacility> facilities;

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async => facilities;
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
  _MemoryHistoryStorage({this.throwOnSave = false});

  final bool throwOnSave;
  List<IncidentRecord> items = [];

  @override
  Future<void> clearIncidents() async => items = [];

  @override
  Future<List<IncidentRecord>> loadIncidents() async => items;

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    if (throwOnSave) {
      throw StateError('Simulated storage failure');
    }
    items = List<IncidentRecord>.from(incidents);
  }
}

class _ConfigurableDispatchService implements SosDispatchService {
  _ConfigurableDispatchService({this.failureToThrow});

  final AppFailure? failureToThrow;
  int smsCalls = 0;
  int whatsAppCalls = 0;
  int phoneCalls = 0;

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> placeCall(String phoneNumber) async {
    phoneCalls++;
    if (failureToThrow != null) throw failureToThrow!;
  }

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    smsCalls++;
    if (failureToThrow != null) throw failureToThrow!;
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    whatsAppCalls++;
    if (failureToThrow != null) throw failureToThrow!;
  }
}

const _sampleHospital = HealthFacility(
  id: 'h-1',
  name: 'Hospital San José',
  type: HealthFacilityType.hospital,
  latitude: 4.62,
  longitude: -74.09,
  distanceKm: 0.4,
  isEmergency24h: true,
);

const _profileWithContact = EmergencyProfile(
  fullName: 'Ana Torres',
  countdownSeconds: 10,
  contacts: [
    EmergencyContact(
      id: 'c1',
      name: 'Carlos',
      relationship: 'Hermano',
      phone: '+573001112233',
    ),
  ],
);

Future<void> _flushMicrotasks() async {
  await Future<void>.delayed(const Duration(milliseconds: 20));
}

void main() {
  group('MonitorController stability & race condition guards', () {
    test('stale GPS resolution from cancelled Alert A does not overwrite Alert B location', () async {
      final gpsAlertA = Completer<LocationSnapshot>();
      final gpsAlertB = Completer<LocationSnapshot>();

      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => const Stream.empty(),
        ),
        locationService: _QueuedLocationService([
          () => gpsAlertA.future,
          () => gpsAlertB.future,
        ]),
        geocodingService: _StubGeocodingService(address: 'Calle B #20-30'),
        healthApiService: _StubHealthApiService(
          facilities: const [_sampleHospital],
        ),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(monitor.dispose);

      // Inicia Alerta A y se cancela antes de que resuelva su GPS.
      monitor.triggerManualSos();
      expect(monitor.hasActiveAlert, isTrue);
      expect(monitor.isEnrichingContext, isTrue);
      await monitor.cancelActiveAlert();
      expect(monitor.hasActiveAlert, isFalse);
      expect(monitor.isEnrichingContext, isFalse);

      // Inicia Alerta B con su propia sesión.
      monitor.triggerManualSos();
      expect(monitor.hasActiveAlert, isTrue);
      expect(monitor.isEnrichingContext, isTrue);

      // Resuelve GPS de Alerta B primero.
      gpsAlertB.complete(
        LocationSnapshot(
          latitude: 6.2442,
          longitude: -75.5812,
          timestamp: DateTime(2026, 12, 15, 11, 0),
        ),
      );
      await _flushMicrotasks();
      expect(monitor.alertLocation?.latitude, closeTo(6.2442, 0.0001));
      expect(monitor.alertLocation?.longitude, closeTo(-75.5812, 0.0001));
      expect(monitor.isEnrichingContext, isFalse);

      // Ahora resuelve tardíamente el GPS de Alerta A: NO debe sobrescribir Alerta B.
      gpsAlertA.complete(
        LocationSnapshot(
          latitude: 4.6097,
          longitude: -74.0817,
          timestamp: DateTime(2026, 12, 15, 10, 55),
        ),
      );
      await _flushMicrotasks();

      expect(monitor.alertLocation?.latitude, closeTo(6.2442, 0.0001));
      expect(monitor.alertLocation?.longitude, closeTo(-75.5812, 0.0001));
      expect(monitor.alertLocation?.address, 'Calle B #20-30');
    });

    test('cancelling an alert clears alertLocation/alertNearestHospital and subsequent false positive does not inherit them', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => const Stream.empty(),
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.65,
            longitude: -74.05,
            timestamp: DateTime(2026, 12, 15, 12, 0),
          ),
        ]),
        geocodingService: _StubGeocodingService(address: 'Carrera 7 #70-10'),
        healthApiService: _StubHealthApiService(
          facilities: const [_sampleHospital],
        ),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(monitor.dispose);

      monitor.triggerManualSos();
      await _flushMicrotasks();
      expect(monitor.alertLocation, isNotNull);
      expect(monitor.alertNearestHospital, isNotNull);

      await monitor.cancelActiveAlert();
      expect(monitor.alertLocation, isNull);
      expect(monitor.alertNearestHospital, isNull);
      expect(monitor.contextNotice, isNull);
      expect(monitor.dispatchStatusMessage, isNull);
      expect(monitor.hasDispatchError, isFalse);
      expect(monitor.isEnrichingContext, isFalse);

      // Un falso positivo posterior no debe heredar coordenadas ni hospital previos.
      monitor.simulatePocketFalsePositive();
      await _flushMicrotasks();

      final falsePositive = historyController.incidents.firstWhere(
        (i) => i.outcome == IncidentOutcome.falsePositiveFiltered,
      );
      expect(falsePositive.latitude, isNull);
      expect(falsePositive.longitude, isNull);
      expect(falsePositive.address, isNull);
      expect(falsePositive.nearestHospitalName, isNull);
    });

    test('DispatchFailure prevents logging IncidentOutcome.dispatched while successful dispatch logs and enriches late GPS', () async {
      // Caso 1: fallo de despacho NO registra incidente como dispatched.
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final failedHistory = HistoryController(storage: _MemoryHistoryStorage());
      await failedHistory.load();

      final failingMonitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => const Stream.empty(),
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.61,
            longitude: -74.08,
            timestamp: DateTime(2026, 12, 15, 12, 10),
          ),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(
          failureToThrow: const DispatchFailure('No hay app de SMS.'),
        ),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: failedHistory,
      );
      addTearDown(failingMonitor.dispose);

      failingMonitor.triggerManualSos();
      final smsError = await failingMonitor.dispatchSmsNow();
      expect(smsError, 'No hay app de SMS.');
      expect(failingMonitor.hasDispatchError, isTrue);
      expect(
        failedHistory.incidents.where(
          (i) => i.outcome == IncidentOutcome.dispatched,
        ),
        isEmpty,
      );

      final waError = await failingMonitor.dispatchWhatsAppNow();
      expect(waError, 'No hay app de SMS.');
      final callError = await failingMonitor.dispatchCallNow();
      expect(callError, 'No hay app de SMS.');
      expect(failedHistory.incidents, isEmpty);

      // Caso 2: despacho exitoso antes de GPS tardío actualiza el mismo incidente via upsert.
      final lateGps = Completer<LocationSnapshot>();
      final successHistory = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await successHistory.load();

      final successMonitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => const Stream.empty(),
        ),
        locationService: _QueuedLocationService([() => lateGps.future]),
        geocodingService: _StubGeocodingService(address: 'Calle 100 #15-20'),
        healthApiService: _StubHealthApiService(
          facilities: const [_sampleHospital],
        ),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: successHistory,
      );
      addTearDown(successMonitor.dispose);

      successMonitor.triggerManualSos();
      expect(await successMonitor.dispatchSmsNow(), isNull);
      expect(successHistory.incidents, hasLength(1));
      expect(
        successHistory.incidents.first.outcome,
        IncidentOutcome.dispatched,
      );
      expect(successHistory.incidents.first.latitude, isNull);

      lateGps.complete(
        LocationSnapshot(
          latitude: 4.686,
          longitude: -74.051,
          timestamp: DateTime(2026, 12, 15, 12, 15),
        ),
      );
      await _flushMicrotasks();

      expect(successHistory.incidents, hasLength(1));
      expect(successHistory.incidents.first.latitude, closeTo(4.686, 0.0001));
      expect(successHistory.incidents.first.address, 'Calle 100 #15-20');
      expect(
        successHistory.incidents.first.nearestHospitalName,
        _sampleHospital.name,
      );
    });

    test('immediate sensor stream error leaves isMonitoring false and sensorUnavailable true', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      // Caso 1: error síncrono disparado dentro de .listen(...) antes de que retorne.
      final syncMonitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => _ImmediateSyncErrorStream(
            const SensorUnavailableFailure('Acelerómetro no disponible.'),
          ),
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.6,
            longitude: -74.0,
            timestamp: DateTime(2026, 12, 15),
          ),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(syncMonitor.dispose);

      syncMonitor.startMonitoring();

      expect(syncMonitor.isMonitoring, isFalse);
      expect(syncMonitor.sensorUnavailable, isTrue);
      expect(syncMonitor.sensorWarning, 'Acelerómetro no disponible.');

      // Caso 2: error inmediato en Stream.error(...) (microtask).
      final asyncMonitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => Stream<SensorSample>.error(
            const SensorUnavailableFailure('Sin sensores en el dispositivo.'),
          ),
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.6,
            longitude: -74.0,
            timestamp: DateTime(2026, 12, 15),
          ),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(asyncMonitor.dispose);

      asyncMonitor.startMonitoring();
      await _flushMicrotasks();

      expect(asyncMonitor.isMonitoring, isFalse);
      expect(asyncMonitor.sensorUnavailable, isTrue);
      expect(asyncMonitor.sensorWarning, 'Sin sensores en el dispositivo.');
    });

    test('unexpected sensor stream close stops monitoring cleanly and fire-and-forget history failure is swallowed', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final throwingHistory = HistoryController(
        storage: _MemoryHistoryStorage(throwOnSave: true),
      );
      await throwingHistory.load();

      final controller = StreamController<SensorSample>();
      addTearDown(() async {
        if (!controller.isClosed) await controller.close();
      });

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => controller.stream,
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.6,
            longitude: -74.0,
            timestamp: DateTime(2026, 12, 15),
          ),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: throwingHistory,
      );
      addTearDown(monitor.dispose);

      await monitor.toggleMonitoring();
      expect(monitor.isMonitoring, isTrue);

      // Cierre inesperado del stream de sensores.
      await controller.close();
      await _flushMicrotasks();
      expect(monitor.isMonitoring, isFalse);
      expect(monitor.sensorWarning, isNotNull);

      // Un falso positivo con error en storage no debe producir excepción no capturada.
      monitor.simulatePocketFalsePositive();
      await _flushMicrotasks();
      expect(throwingHistory.incidents, hasLength(1));
    });

    test('GPS precheck failure does not stop monitoring and reactive gyroscope fallback updates engine and feedback', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final sensorController = StreamController<SensorSample>();
      final gyroNotifier = ValueNotifier<bool>(true);
      final engine = CrashDetectionEngine();
      addTearDown(() async {
        gyroNotifier.dispose();
        if (!sensorController.isClosed) await sensorController.close();
      });

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => sensorController.stream,
          gyroscopeNotifier: gyroNotifier,
        ),
        locationService: _QueuedLocationService([
          () async => throw const PermissionDeniedFailure(),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
        engine: engine,
      );
      addTearDown(monitor.dispose);

      monitor.startMonitoring();
      await _flushMicrotasks();

      // El escudo inercial sigue activo pese a falta de permiso GPS.
      expect(monitor.isMonitoring, isTrue);
      expect(monitor.locationPrecheckFailure, isA<PermissionDeniedFailure>());
      expect(monitor.lastStatusFeedback, contains('Escudo inercial activo'));

      // Caída en vivo del giroscopio actualiza motor y mensaje reactivamente.
      gyroNotifier.value = false;
      expect(engine.gyroscopeAvailable, isFalse);
      expect(
        monitor.lastStatusFeedback,
        'Monitoreo activo en modo degradado (solo acelerómetro).',
      );
    });

    test('live GPS speed stream feeds suddenSpeedDrop into engine and cancels on stopMonitoring', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final sensorController = StreamController<SensorSample>();
      bool locationStreamCancelled = false;
      final locationController = StreamController<LocationSnapshot>(
        onCancel: () {
          locationStreamCancelled = true;
        },
      );
      addTearDown(() async {
        if (!sensorController.isClosed) await sensorController.close();
        if (!locationController.isClosed) await locationController.close();
      });

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => sensorController.stream,
        ),
        locationService: _QueuedLocationService([
          () async => LocationSnapshot(
            latitude: 4.61,
            longitude: -74.08,
            speedMetersPerSecond: 10.0,
            timestamp: DateTime.now(),
          ),
        ], streamFactory: () => locationController.stream),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(monitor.dispose);

      monitor.startMonitoring();
      await _flushMicrotasks();
      expect(monitor.liveSpeedMetersPerSecond, closeTo(10.0, 0.01));

      // Muestra previa al impacto sin speed explícito hereda 10 m/s del GPS en vivo.
      final t0 = DateTime.now();
      sensorController.add(
        SensorSample(
          ax: 0,
          ay: 0,
          az: 9.8,
          gx: 0.1,
          gy: 0.1,
          gz: 0.0,
          timestamp: t0,
        ),
      );
      await _flushMicrotasks();

      // Impacto fuerte + frenado brusco reportado por stream GPS.
      locationController.add(
        LocationSnapshot(
          latitude: 4.6101,
          longitude: -74.0801,
          speedMetersPerSecond: 0.5,
          timestamp: t0.add(const Duration(milliseconds: 120)),
        ),
      );
      await _flushMicrotasks();
      expect(monitor.liveSpeedMetersPerSecond, closeTo(0.5, 0.01));

      sensorController.add(
        SensorSample(
          ax: 38.0,
          ay: -28.0,
          az: 24.0,
          gx: 4.5,
          gy: 3.8,
          gz: -2.6,
          timestamp: t0.add(const Duration(milliseconds: 150)),
        ),
      );
      for (int i = 1; i <= 6; i++) {
        sensorController.add(
          SensorSample(
            ax: 0.4,
            ay: 9.7,
            az: 0.3,
            gx: 0.05,
            gy: 0.08,
            gz: 0.04,
            timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
          ),
        );
      }
      await _flushMicrotasks();

      expect(monitor.hasActiveAlert, isTrue);
      expect(
        monitor.activeAssessment?.scoreBreakdown?.speedDropPoints,
        greaterThan(0),
      );
      expect(
        monitor.activeAssessment?.reason,
        contains('frenado súbito por GPS'),
      );

      await monitor.stopMonitoring();
      expect(locationStreamCancelled, isTrue);
      expect(monitor.liveSpeedMetersPerSecond, isNull);
    });

    test('alertContextFailure preserves location failure during SOS and clears on cancel', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () => const Stream.empty(),
        ),
        locationService: _QueuedLocationService([
          () async => throw const PermissionPermanentlyDeniedFailure(),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(monitor.dispose);

      monitor.triggerManualSos();
      await _flushMicrotasks();

      expect(
        monitor.alertContextFailure,
        isA<PermissionPermanentlyDeniedFailure>(),
      );
      expect(await monitor.openAppSettings(), isTrue);
      expect(await monitor.openLocationSettings(), isTrue);

      await monitor.cancelActiveAlert();
      expect(monitor.alertContextFailure, isNull);
    });

    test('hanging native stream cancel times out cleanly without freezing toggleMonitoring', () async {
      final profileController = ProfileController(
        storage: _MemoryProfileStorage(_profileWithContact),
      );
      await profileController.load();
      final historyController = HistoryController(
        storage: _MemoryHistoryStorage(),
      );
      await historyController.load();

      final hangingCancelCompleter = Completer<void>();
      final controllers = <StreamController<SensorSample>>[];
      addTearDown(() async {
        if (!hangingCancelCompleter.isCompleted) {
          hangingCancelCompleter.complete();
        }
        for (final c in controllers) {
          if (!c.isClosed) await c.close();
        }
      });

      final monitor = MonitorController(
        sensorService: _ConfigurableSensorService(
          streamFactory: () {
            final c = StreamController<SensorSample>(
              onCancel: () => hangingCancelCompleter.future,
            );
            controllers.add(c);
            return c.stream;
          },
        ),
        locationService: _QueuedLocationService([
          () async => throw const LocationDisabledFailure(),
        ]),
        geocodingService: _StubGeocodingService(),
        healthApiService: _StubHealthApiService(),
        dispatchService: _ConfigurableDispatchService(),
        alertFeedbackService: const NoOpAlertFeedbackService(),
        profileController: profileController,
        historyController: historyController,
      );
      addTearDown(monitor.dispose);

      await monitor.toggleMonitoring();
      expect(monitor.isMonitoring, isTrue);
      expect(monitor.isTogglingMonitor, isFalse);

      // Pausar aunque el stream nativo nunca complete su cancel(): debe liberarse en <= 3s.
      await monitor.toggleMonitoring().timeout(const Duration(seconds: 4));
      expect(monitor.isMonitoring, isFalse);
      expect(monitor.isTogglingMonitor, isFalse);

      // Puede reactivar el escudo sin quedar congelado.
      await monitor.toggleMonitoring();
      expect(monitor.isMonitoring, isTrue);
      expect(monitor.isTogglingMonitor, isFalse);
    });
  });
}
