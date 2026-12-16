import 'dart:async';
import 'dart:math' as math;

import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/domain/crash_detection_engine.dart';
import 'package:crash_sos/domain/emergency_dispatch_guard.dart';
import 'package:crash_sos/domain/sos_message_builder.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:crash_sos/services/alert_feedback_service.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/sensor_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter/foundation.dart';

class MonitorController extends ChangeNotifier {
  MonitorController({
    required this._sensorService,
    required this._locationService,
    required this._geocodingService,
    required this._healthApiService,
    required this._dispatchService,
    required this._profileController,
    required this._historyController,
    AlertFeedbackService? alertFeedbackService,
    CrashDetectionEngine? engine,
    EmergencyDispatchGuard? dispatchGuard,
  }) : _alertFeedbackService =
           alertFeedbackService ?? DeviceAlertFeedbackService(),
       _engine =
           engine ??
           CrashDetectionEngine(
             profile: _profileController.profile.preferredSensitivity,
           ),
       _dispatchGuard = dispatchGuard ?? const EmergencyDispatchGuard(),
       _lastSyncedProfileSensitivity =
           _profileController.profile.preferredSensitivity {
    _sensorService.gyroscopeAvailability?.addListener(
      _onGyroscopeAvailabilityChanged,
    );
    _profileController.addListener(_onProfileChanged);
  }

  static const Duration _warmLocationMaxAge = Duration(minutes: 2);

  final SensorService _sensorService;
  final LocationService _locationService;
  final GeocodingApiService _geocodingService;
  final NearbyHealthApiService _healthApiService;
  final SosDispatchService _dispatchService;
  final AlertFeedbackService _alertFeedbackService;
  final ProfileController _profileController;
  final HistoryController _historyController;
  final CrashDetectionEngine _engine;
  final EmergencyDispatchGuard _dispatchGuard;

  int _monitorSessionId = 0;
  SensitivityProfile _lastSyncedProfileSensitivity;
  StreamSubscription<SensorSample>? _sensorSub;
  StreamSubscription<LocationSnapshot>? _locationSpeedSub;
  Timer? _countdownTimer;

  bool _isMonitoring = false;
  bool _isTogglingMonitor = false;
  bool _sensorUnavailable = false;
  String? _sensorWarning;
  AppFailure? _locationPrecheckFailure;
  bool _locationWarningAcknowledged = false;
  double? _liveSpeedMps;
  LocationSnapshot? _lastWarmLocation;
  DateTime? _lastWarmLocationAt;
  double _currentGForce = 1.0;
  double _peakSessionGForce = 1.0;
  double _currentAngularVelocity = 0.0;
  DateTime _lastUiSampleUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  // Estado de alerta activa (cuenta regresiva / despacho SOS).
  int _alertSessionId = 0;
  int _incidentIdSequence = 0;
  bool _hasActiveAlert = false;
  bool _alertCountdownExpired = false;
  bool _alertLoggedAsDispatched = false;
  String? _dispatchedIncidentId;
  int _remainingSeconds = 15;
  int _totalCountdownSeconds = 15;
  CrashAssessment? _activeAssessment;
  LocationSnapshot? _alertLocation;
  HealthFacility? _alertNearestHospital;
  bool _isEnrichingContext = false;
  String? _contextNotice;
  AppFailure? _alertContextFailure;
  String? _dispatchStatusMessage;
  bool _hasDispatchError = false;

  // Estado de advertencias moderadas o falsos positivos filtrados.
  CrashAssessment? _pendingModerateWarning;
  String? _lastStatusFeedback;

  bool _disposed = false;

  bool get isMonitoring => _isMonitoring;
  bool get isTogglingMonitor => _isTogglingMonitor;
  bool get sensorUnavailable => _sensorUnavailable;
  bool get gyroscopeAvailable => _sensorService.gyroscopeAvailable;
  String? get sensorWarning => _sensorWarning;
  AppFailure? get locationPrecheckFailure => _locationPrecheckFailure;
  AppFailure? get unacknowledgedLocationWarning {
    final failure = _locationPrecheckFailure;
    if (!_isMonitoring || _locationWarningAcknowledged || failure == null) {
      return null;
    }
    if (failure is LocationDisabledFailure ||
        failure is PermissionDeniedFailure ||
        failure is PermissionPermanentlyDeniedFailure) {
      return failure;
    }
    return null;
  }

  void acknowledgeLocationWarning() {
    _locationWarningAcknowledged = true;
  }
  double? get liveSpeedMetersPerSecond => _liveSpeedMps;
  SensitivityProfile get sensitivityProfile => _engine.profile;
  bool get isVerifyingPostImpact =>
      _engine.phase == DetectionPhase.verifyingPostImpact;

  double get currentGForce => _currentGForce;
  double get peakSessionGForce => _peakSessionGForce;
  double get currentAngularVelocity => _currentAngularVelocity;

  bool get hasActiveAlert => _hasActiveAlert;
  bool get alertCountdownExpired => _alertCountdownExpired;
  int get remainingSeconds => _remainingSeconds;
  int get totalCountdownSeconds => _totalCountdownSeconds;
  CrashAssessment? get activeAssessment => _activeAssessment;
  LocationSnapshot? get alertLocation => _alertLocation;
  HealthFacility? get alertNearestHospital => _alertNearestHospital;
  bool get isEnrichingContext => _isEnrichingContext;
  String? get contextNotice => _contextNotice;
  AppFailure? get alertContextFailure => _alertContextFailure;
  String? get dispatchStatusMessage => _dispatchStatusMessage;
  bool get hasDispatchError => _hasDispatchError;

  CrashAssessment? get pendingModerateWarning => _pendingModerateWarning;
  String? get lastStatusFeedback => _lastStatusFeedback;

  Future<bool> openAppSettings() => _locationService.openAppSettings();
  Future<bool> openLocationSettings() =>
      _locationService.openLocationSettings();

  LocationSnapshot? get _recentWarmLocation {
    final warm = _lastWarmLocation;
    final recordedAt = _lastWarmLocationAt;
    if (warm == null || recordedAt == null) return null;
    if (DateTime.now().difference(recordedAt).abs() >= _warmLocationMaxAge) {
      return null;
    }
    return warm;
  }

  void _onGyroscopeAvailabilityChanged() {
    if (_disposed) return;
    final available = _sensorService.gyroscopeAvailable;
    _engine.gyroscopeAvailable = available;
    if (_isMonitoring && !available) {
      _lastStatusFeedback =
          'Monitoreo activo en modo degradado (solo acelerómetro).';
    }
    _safeNotify();
  }

  String get currentSosMessage => SosMessageBuilder.build(
    profile: _profileController.profile,
    assessment: _activeAssessment,
    location: _alertLocation,
    nearestHospital: _alertNearestHospital,
  );

  void _onProfileChanged() {
    if (_disposed) return;
    final preferred = _profileController.profile.preferredSensitivity;
    if (preferred != _lastSyncedProfileSensitivity) {
      _lastSyncedProfileSensitivity = preferred;
      if (_engine.profile != preferred) {
        _engine.updateProfile(preferred);
        _safeNotify();
      }
    }
  }

  void setSensitivityProfile(SensitivityProfile profile) {
    _engine.updateProfile(profile);
    _lastSyncedProfileSensitivity = profile;
    _lastStatusFeedback =
        'Perfil actualizado a ${profile.label} (umbral ${profile.gThreshold.toStringAsFixed(1)} G).';
    _safeNotify();
    unawaited(_profileController.updateSensitivityProfile(profile));
  }

  void startMonitoring() {
    if (_isMonitoring || _disposed) return;
    _monitorSessionId++;
    final monitorSessionId = _monitorSessionId;
    _sensorUnavailable = false;
    _sensorWarning = null;
    _locationPrecheckFailure = null;
    _locationWarningAcknowledged = false;
    _liveSpeedMps = null;
    _peakSessionGForce = 1.0;
    _engine.reset();
    _engine.gyroscopeAvailable = _sensorService.gyroscopeAvailable;
    _isMonitoring = true;
    _lastStatusFeedback = _sensorService.gyroscopeAvailable
        ? 'Monitoreo activo con acelerómetro y giroscopio.'
        : 'Monitoreo activo en modo degradado (solo acelerómetro).';

    try {
      final sub = _sensorService.watchSensors().listen(
        _onSensorSample,
        onError: (Object err) {
          _monitorSessionId++;
          _sensorSub = null;
          _cancelLocationSpeedStream();
          _sensorUnavailable = true;
          _isMonitoring = false;
          _sensorWarning = err is AppFailure
              ? err.message
              : const SensorUnavailableFailure().message;
          _lastStatusFeedback = _sensorWarning;
          _safeNotify();
        },
        onDone: () {
          if (!_isMonitoring) return;
          _monitorSessionId++;
          _sensorSub = null;
          _cancelLocationSpeedStream();
          _isMonitoring = false;
          _engine.reset();
          _sensorWarning = 'El flujo de sensores se detuvo inesperadamente. Reactiva el monitoreo para continuar.';
          _lastStatusFeedback = _sensorWarning;
          _safeNotify();
        },
        cancelOnError: true,
      );
      if (_isMonitoring &&
          !_disposed &&
          monitorSessionId == _monitorSessionId) {
        _sensorSub = sub;
        unawaited(_precheckLocationAndSpeed(monitorSessionId));
      } else {
        unawaited(sub.cancel());
      }
    } catch (err) {
      _monitorSessionId++;
      _sensorSub = null;
      _cancelLocationSpeedStream();
      _sensorUnavailable = true;
      _isMonitoring = false;
      _sensorWarning = err is AppFailure
          ? err.message
          : const SensorUnavailableFailure().message;
      _lastStatusFeedback = _sensorWarning;
    }

    _safeNotify();
  }

  Future<void> _cancelSubscriptionSafely(StreamSubscription<dynamic>? sub) async {
    if (sub == null) return;
    try {
      await sub.cancel().timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
    } catch (_) {
      // Evita que un stream nativo lento o fallido congele la transición del escudo.
    }
  }

  void _cancelLocationSpeedStream() {
    final locSub = _locationSpeedSub;
    _locationSpeedSub = null;
    _liveSpeedMps = null;
    if (locSub != null) {
      unawaited(_cancelSubscriptionSafely(locSub));
    }
  }

  Future<void> _precheckLocationAndSpeed(int monitorSessionId) async {
    try {
      final snapshot = await _locationService.getCurrentLocation();
      if (_disposed ||
          !_isMonitoring ||
          monitorSessionId != _monitorSessionId) {
        return;
      }
      _locationPrecheckFailure = null;
      _recordWarmLocation(snapshot);
      _startLocationSpeedStream(monitorSessionId);
      _safeNotify();
    } on AppFailure catch (e) {
      if (_disposed ||
          !_isMonitoring ||
          monitorSessionId != _monitorSessionId) {
        return;
      }
      // No detiene el escudo inercial; informa de forma no bloqueante.
      _locationPrecheckFailure = e;
      _lastStatusFeedback = 'Escudo inercial activo sin GPS: ${e.message}';
      _safeNotify();
    } catch (_) {
      if (_disposed ||
          !_isMonitoring ||
          monitorSessionId != _monitorSessionId) {
        return;
      }
      _locationPrecheckFailure = const LocationDisabledFailure(
        'No se pudo inicializar el GPS; el escudo inercial sigue activo.',
      );
      _lastStatusFeedback =
          'Escudo inercial activo (GPS no disponible temporalmente).';
      _safeNotify();
    }
  }

  void _recordWarmLocation(LocationSnapshot snapshot) {
    _lastWarmLocation = snapshot;
    _lastWarmLocationAt = DateTime.now();
    final speed = snapshot.speedMetersPerSecond;
    if (speed != null && speed.isFinite && speed >= 0) {
      _liveSpeedMps = speed;
    }
  }

  void _startLocationSpeedStream(int monitorSessionId) {
    final prev = _locationSpeedSub;
    _locationSpeedSub = null;
    if (prev != null) {
      unawaited(prev.cancel());
    }

    try {
      final sub = _locationService.watchLocationStream().listen(
        (snapshot) {
          if (_disposed ||
              !_isMonitoring ||
              monitorSessionId != _monitorSessionId) {
            return;
          }
          _locationPrecheckFailure = null;
          _recordWarmLocation(snapshot);
        },
        onError: (_) {
          _liveSpeedMps = null;
        },
        onDone: () {
          if (monitorSessionId == _monitorSessionId) {
            _locationSpeedSub = null;
          }
        },
      );

      if (_isMonitoring &&
          !_disposed &&
          monitorSessionId == _monitorSessionId) {
        _locationSpeedSub = sub;
      } else {
        unawaited(sub.cancel());
      }
    } catch (_) {
      // No interrumpe el escudo inercial si falla el flujo de velocidad GPS.
    }
  }

  Future<void> stopMonitoring() async {
    _monitorSessionId++;
    final sub = _sensorSub;
    _sensorSub = null;
    final locSub = _locationSpeedSub;
    _locationSpeedSub = null;
    _liveSpeedMps = null;
    _locationPrecheckFailure = null;
    _locationWarningAcknowledged = false;
    _isMonitoring = false;
    _engine.reset();
    _lastStatusFeedback = 'Monitoreo pausado por el usuario.';
    _safeNotify();
    await Future.wait([
      _cancelSubscriptionSafely(sub),
      _cancelSubscriptionSafely(locSub),
    ]);
  }

  Future<void> toggleMonitoring() async {
    if (_isTogglingMonitor || _disposed) return;
    _isTogglingMonitor = true;
    _safeNotify();
    try {
      if (_isMonitoring) {
        await stopMonitoring();
      } else {
        startMonitoring();
      }
    } finally {
      _isTogglingMonitor = false;
      _safeNotify();
    }
  }

  void _onSensorSample(SensorSample sample) {
    if (!sample.gForce.isFinite || !sample.angularVelocity.isFinite) {
      return;
    }
    final gyroAvailable = _sensorService.gyroscopeAvailable;
    if (_engine.gyroscopeAvailable != gyroAvailable) {
      _engine.gyroscopeAvailable = gyroAvailable;
      if (!gyroAvailable) {
        _lastStatusFeedback =
            'Monitoreo activo en modo degradado (solo acelerómetro).';
      }
    }
    _currentGForce = sample.gForce;
    _currentAngularVelocity = sample.angularVelocity;
    _peakSessionGForce = math.max(_peakSessionGForce, sample.gForce);

    final effectiveSpeed = sample.speedMetersPerSecond ?? _liveSpeedMps;
    final enrichedSample =
        sample.speedMetersPerSecond == null && effectiveSpeed != null
        ? SensorSample(
            ax: sample.ax,
            ay: sample.ay,
            az: sample.az,
            gx: sample.gx,
            gy: sample.gy,
            gz: sample.gz,
            timestamp: sample.timestamp,
            speedMetersPerSecond: effectiveSpeed,
          )
        : sample;

    if (!_hasActiveAlert) {
      final assessment = _engine.processSample(enrichedSample);
      if (assessment != null) {
        _handleAssessment(assessment);
        return;
      }
    }

    // Limita el refresco de UI a ~10 Hz para ahorrar batería.
    final now = DateTime.now();
    if (now.difference(_lastUiSampleUpdate).inMilliseconds >= 100) {
      _lastUiSampleUpdate = now;
      _safeNotify();
    }
  }

  void _handleAssessment(CrashAssessment assessment) {
    if (assessment.isFalsePositiveFiltered) {
      _lastStatusFeedback = assessment.reason;
      unawaited(
        _recordIncidentSafely(
          _buildIncidentRecord(
            assessment: assessment,
            outcome: IncidentOutcome.falsePositiveFiltered,
          ),
        ),
      );
      _safeNotify();
      return;
    }

    if (assessment.triggersSosCountdown) {
      _startAlertFlow(assessment: assessment);
      return;
    }

    if (assessment.severity == CrashSeverity.moderate) {
      _pendingModerateWarning = assessment;
      _lastStatusFeedback = assessment.reason;
      unawaited(
        _recordIncidentSafely(
          _buildIncidentRecord(
            assessment: assessment,
            outcome: IncidentOutcome.warningLogged,
          ),
        ),
      );
      _safeNotify();
      return;
    }

    _lastStatusFeedback = assessment.reason;
    _safeNotify();
  }

  void dismissModerateWarning() {
    _pendingModerateWarning = null;
    _lastStatusFeedback = 'Confirmaste que te encuentras bien.';
    _safeNotify();
  }

  void escalateModerateWarningToSos() {
    final warning = _pendingModerateWarning;
    _pendingModerateWarning = null;
    _startAlertFlow(assessment: warning);
  }

  /// Activa el flujo SOS manualmente desde el botón de pánico.
  void triggerManualSos() {
    final manualAssessment = CrashAssessment(
      severityScore: 100,
      severity: CrashSeverity.critical,
      peakGForce: _currentGForce,
      peakAngularVelocity: _currentAngularVelocity,
      postImpactStillness: false,
      isFalsePositiveFiltered: false,
      reason: 'Alerta SOS activada manualmente por el usuario.',
      timestamp: DateTime.now(),
      source: DetectionSource.manual,
    );
    _startAlertFlow(assessment: manualAssessment);
  }

  // --- Simulador de Laboratorio (inyecta muestras reales al CrashDetectionEngine) ---

  void simulateCriticalImpact() {
    final t0 = DateTime.now();
    final samples = <SensorSample>[
      SensorSample(
        ax: 0,
        ay: 0,
        az: 9.8,
        gx: 0.1,
        gy: 0.1,
        gz: 0.0,
        timestamp: t0,
        speedMetersPerSecond: 9.5,
      ),
      SensorSample(
        ax: 38.0,
        ay: -28.0,
        az: 24.0,
        gx: 4.5,
        gy: 3.8,
        gz: -2.6,
        timestamp: t0.add(const Duration(milliseconds: 100)),
        speedMetersPerSecond: 1.5,
      ),
      for (int i = 1; i <= 6; i++)
        SensorSample(
          ax: 0.4,
          ay: 9.7,
          az: 0.3,
          gx: 0.05,
          gy: 0.08,
          gz: 0.04,
          timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
          speedMetersPerSecond: 0.0,
        ),
    ];
    _runSimulatedBurst(samples);
  }

  void simulateModerateFall() {
    final t0 = DateTime.now();
    final gTarget =
        _engine.profile.gThreshold * 1.05 * SensorSample.standardGravity;
    final samples = <SensorSample>[
      SensorSample(
        ax: gTarget,
        ay: 2.0,
        az: 3.0,
        gx: 1.8,
        gy: 1.4,
        gz: 0.8,
        timestamp: t0,
      ),
      for (int i = 1; i <= 6; i++)
        SensorSample(
          ax: 1.5,
          ay: 9.6,
          az: 0.8,
          gx: 0.45,
          gy: 0.4,
          gz: 0.35,
          timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
        ),
    ];
    _runSimulatedBurst(samples);
  }

  void simulatePocketFalsePositive() {
    final t0 = DateTime.now();
    final gTarget =
        _engine.profile.gThreshold * 1.15 * SensorSample.standardGravity;
    final samples = <SensorSample>[
      SensorSample(
        ax: gTarget,
        ay: 4.0,
        az: 2.0,
        gx: 2.2,
        gy: 1.5,
        gz: 1.0,
        timestamp: t0,
      ),
      // El usuario sigue caminando/moviéndose con normalidad tras guardar el celular.
      for (int i = 1; i <= 6; i++)
        SensorSample(
          ax: i.isEven ? 6.5 : -5.5,
          ay: 12.2,
          az: 4.2,
          gx: 1.8,
          gy: 1.5,
          gz: 1.2,
          timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
        ),
    ];
    _runSimulatedBurst(samples);
  }

  void _runSimulatedBurst(List<SensorSample> samples) {
    final assessment = _engine.evaluateSequence(samples, isSimulated: true);
    if (assessment != null) {
      _currentGForce = assessment.peakGForce;
      _peakSessionGForce = math.max(_peakSessionGForce, assessment.peakGForce);
      _currentAngularVelocity = assessment.peakAngularVelocity;
      _handleAssessment(assessment);
    }
  }

  // --- Flujo de cuenta regresiva y despacho SOS ---

  void _startAlertFlow({CrashAssessment? assessment}) {
    _countdownTimer?.cancel();
    final configuredSeconds = _profileController.profile.countdownSeconds;
    _alertSessionId++;
    final sessionId = _alertSessionId;

    _hasActiveAlert = true;
    _alertCountdownExpired = false;
    _alertLoggedAsDispatched = false;
    _dispatchedIncidentId = null;
    _activeAssessment = assessment;
    _totalCountdownSeconds = configuredSeconds;
    _remainingSeconds = configuredSeconds;
    _alertLocation = null;
    _alertNearestHospital = null;
    _isEnrichingContext = false;
    _contextNotice = null;
    _alertContextFailure = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _safeNotify();

    unawaited(_alertFeedbackService.setKeepScreenOn(true));
    _triggerAlertFeedback();
    unawaited(_enrichAlertContext());

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 1) {
        _remainingSeconds--;
        _triggerAlertFeedback();
        _safeNotify();
      } else {
        _remainingSeconds = 0;
        _alertCountdownExpired = true;
        timer.cancel();
        _stopAlertFeedback();
        _safeNotify();
        unawaited(_onCountdownExpired(sessionId));
      }
    });
  }

  void _triggerAlertFeedback() {
    unawaited(_alertFeedbackService.triggerCountdownPulse());
  }

  void _stopAlertFeedback() {
    unawaited(_alertFeedbackService.stopAlertFeedback());
    unawaited(_alertFeedbackService.setKeepScreenOn(false));
  }

  Future<void> _enrichAlertContext() async {
    final sessionId = _alertSessionId;
    _isEnrichingContext = true;
    _alertContextFailure = null;
    final warm = _recentWarmLocation;
    if (warm != null && _alertLocation == null) {
      _alertLocation = warm.copyWith(isCached: true);
    }
    _contextNotice = 'Obteniendo ubicación GPS y centro médico más cercano...';
    _safeNotify();

    try {
      final location = await _locationService.getCurrentLocation();
      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;
      _alertContextFailure = null;
      _alertLocation = location;
      _contextNotice = location.isCached
          ? 'Usando última ubicación GPS conocida. Consultando dirección...'
          : 'GPS fijado. Consultando dirección y hospital más cercano...';
      _safeNotify();
      await _syncDispatchedIncidentContext(sessionId);
      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;

      final results = await Future.wait([
        _geocodingService
            .reverseGeocode(
              latitude: location.latitude,
              longitude: location.longitude,
            )
            .then<String?>((value) => value)
            .catchError((_) => null),
        _healthApiService
            .findNearbyFacilities(
              latitude: location.latitude,
              longitude: location.longitude,
            )
            .then<List<HealthFacility>>((value) => value)
            .catchError((_) => const <HealthFacility>[]),
      ]);

      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;
      final address = results[0] as String?;
      final facilities = results[1] as List<HealthFacility>;

      if (address != null && address.isNotEmpty) {
        _alertLocation = location.copyWith(address: address);
      }
      if (facilities.isNotEmpty) {
        _alertNearestHospital = facilities.first;
      }

      if (address == null && facilities.isEmpty) {
        _contextNotice = 'Sin acceso a internet: el SOS incluirá tus coordenadas GPS exactas.';
      } else {
        _contextNotice = null;
      }
      await _syncDispatchedIncidentContext(sessionId);
    } on AppFailure catch (e) {
      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;
      _alertContextFailure = e;
      _contextNotice =
          '${e.message} Aun así puedes enviar la alerta SOS de inmediato.';
    } catch (_) {
      if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;
      _contextNotice = 'No se pudo resolver la ubicación; el SOS puede enviarse manualmente.';
    } finally {
      if (!_disposed && _hasActiveAlert && sessionId == _alertSessionId) {
        _isEnrichingContext = false;
        _safeNotify();
      }
    }
  }

  DetectionSource get _activeDetectionSource =>
      _activeAssessment?.source ?? DetectionSource.manual;

  void _setDispatchStatus({
    required String message,
    required bool isError,
    bool updateContextNotice = false,
  }) {
    _dispatchStatusMessage = message;
    _hasDispatchError = isError;
    _lastStatusFeedback = message;
    if (updateContextNotice) {
      _contextNotice = message;
    }
    _safeNotify();
  }

  Future<void> _onCountdownExpired(int sessionId) async {
    if (_disposed || !_hasActiveAlert || sessionId != _alertSessionId) return;
    final primary = _profileController.profile.primaryContact;
    final source = _activeDetectionSource;

    if (primary != null) {
      final decision = _dispatchGuard.evaluate(
        targetPhone: primary.phone,
        source: source,
        channel: EmergencyDispatchGuard.channelSms,
      );
      if (decision.isDryRun) {
        await _logDispatchedOnce(sessionId: sessionId);
        if (_disposed || sessionId != _alertSessionId) return;
        _setDispatchStatus(
          message: decision.message,
          isError: false,
          updateContextNotice: true,
        );
        return;
      }
      if (!decision.allowExternalDispatch) {
        _setDispatchStatus(
          message: decision.message,
          isError: true,
          updateContextNotice: true,
        );
        return;
      }

      try {
        await _dispatchService.sendSms(
          phoneNumber: primary.phone,
          message: currentSosMessage,
        );
        if (_disposed || sessionId != _alertSessionId) return;
        await _logDispatchedOnce(sessionId: sessionId);
        if (_disposed || sessionId != _alertSessionId) return;
        _setDispatchStatus(
          message: 'SMS preparado para ${primary.name}.',
          isError: false,
        );
      } on AppFailure catch (e) {
        if (_disposed || sessionId != _alertSessionId) return;
        _setDispatchStatus(
          message: e.message,
          isError: true,
          updateContextNotice: true,
        );
      } catch (_) {
        if (_disposed || sessionId != _alertSessionId) return;
        _setDispatchStatus(
          message: 'No se pudo abrir la app de SMS automáticamente. Usa los botones manuales.',
          isError: true,
          updateContextNotice: true,
        );
      }
      return;
    }

    // Sin contacto configurado: alinea con la UI abriendo marcador asistido (ACTION_DIAL).
    final decision = _dispatchGuard.evaluate(
      targetPhone: AppConfig.defaultEmergencyNumber,
      source: source,
      channel: EmergencyDispatchGuard.channelCall,
    );
    if (decision.isDryRun) {
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return;
      _setDispatchStatus(
        message: decision.message,
        isError: false,
        updateContextNotice: true,
      );
      return;
    }
    if (!decision.allowExternalDispatch) {
      _setDispatchStatus(
        message: decision.message,
        isError: true,
        updateContextNotice: true,
      );
      return;
    }

    try {
      await _dispatchService.placeCall(AppConfig.defaultEmergencyNumber);
      if (_disposed || sessionId != _alertSessionId) return;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return;
      _setDispatchStatus(message: decision.message, isError: false);
    } on AppFailure catch (e) {
      if (_disposed || sessionId != _alertSessionId) return;
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
    } catch (_) {
      if (_disposed || sessionId != _alertSessionId) return;
      _setDispatchStatus(
        message:
            'No se pudo abrir el marcador de emergencias (${AppConfig.defaultEmergencyNumber}).',
        isError: true,
        updateContextNotice: true,
      );
    }
  }

  Future<void> cancelActiveAlert() async {
    _countdownTimer?.cancel();
    _stopAlertFeedback();
    final assessment = _activeAssessment;
    final location = _alertLocation;
    final nearestHospital = _alertNearestHospital;
    _alertSessionId++;
    _hasActiveAlert = false;
    _alertCountdownExpired = false;
    _alertLoggedAsDispatched = false;
    _dispatchedIncidentId = null;
    _activeAssessment = null;
    _alertLocation = null;
    _alertNearestHospital = null;
    _contextNotice = null;
    _alertContextFailure = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _isEnrichingContext = false;
    _lastStatusFeedback = 'Alerta SOS cancelada: confirmaste que estás bien.';
    _safeNotify();

    if (assessment != null) {
      await _recordIncidentSafely(
        _buildIncidentRecord(
          assessment: assessment,
          outcome: IncidentOutcome.cancelledByUser,
          location: location,
          nearestHospital: nearestHospital,
        ),
      );
    }
  }

  void closeDispatchedAlert() {
    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _alertSessionId++;
    _hasActiveAlert = false;
    _alertCountdownExpired = false;
    _alertLoggedAsDispatched = false;
    _dispatchedIncidentId = null;
    _activeAssessment = null;
    _alertLocation = null;
    _alertNearestHospital = null;
    _contextNotice = null;
    _alertContextFailure = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _isEnrichingContext = false;
    _safeNotify();
  }

  Future<String?> dispatchSmsNow({String? customPhone}) async {
    final sessionId = _alertSessionId;
    final primary = _profileController.profile.primaryContact;
    final phone =
        customPhone ?? primary?.phone ?? AppConfig.defaultEmergencyNumber;
    final decision = _dispatchGuard.evaluate(
      targetPhone: phone,
      source: _activeDetectionSource,
      channel: EmergencyDispatchGuard.channelSms,
    );

    if (decision.isDryRun) {
      _countdownTimer?.cancel();
      _stopAlertFeedback();
      _alertCountdownExpired = true;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      _setDispatchStatus(
        message: decision.message,
        isError: false,
        updateContextNotice: true,
      );
      return null;
    }

    if (!decision.allowExternalDispatch) {
      _setDispatchStatus(
        message: decision.message,
        isError: true,
        updateContextNotice: true,
      );
      return decision.message;
    }

    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _alertCountdownExpired = true;
    _safeNotify();
    try {
      await _dispatchService.sendSms(
        phoneNumber: phone,
        message: currentSosMessage,
      );
      if (_disposed || sessionId != _alertSessionId) return null;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      final targetLabel = customPhone == null && primary != null
          ? primary.name
          : 'el contacto configurado';
      _setDispatchStatus(
        message: 'SMS preparado para $targetLabel.',
        isError: false,
      );
      return null;
    } on AppFailure catch (e) {
      if (_disposed || sessionId != _alertSessionId) return e.message;
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir la aplicación de mensajes SMS.';
      if (_disposed || sessionId != _alertSessionId) return msg;
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<String?> dispatchWhatsAppNow({String? customPhone}) async {
    final sessionId = _alertSessionId;
    final primary = _profileController.profile.primaryContact;
    final phone = customPhone ?? primary?.phone;
    final source = _activeDetectionSource;

    if (source != DetectionSource.simulated &&
        (phone == null || phone.trim().isEmpty)) {
      const msg =
          'Configura al menos un contacto de emergencia en Perfil para enviar por WhatsApp.';
      _setDispatchStatus(message: msg, isError: true);
      return msg;
    }

    final decision = _dispatchGuard.evaluate(
      targetPhone: phone ?? '',
      source: source,
      channel: EmergencyDispatchGuard.channelWhatsApp,
    );

    if (decision.isDryRun) {
      _countdownTimer?.cancel();
      _stopAlertFeedback();
      _alertCountdownExpired = true;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      _setDispatchStatus(
        message: decision.message,
        isError: false,
        updateContextNotice: true,
      );
      return null;
    }

    if (!decision.allowExternalDispatch) {
      _setDispatchStatus(
        message: decision.message,
        isError: true,
        updateContextNotice: true,
      );
      return decision.message;
    }

    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _alertCountdownExpired = true;
    _safeNotify();
    try {
      await _dispatchService.sendWhatsApp(
        phoneNumber: phone!,
        message: currentSosMessage,
      );
      if (_disposed || sessionId != _alertSessionId) return null;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      final targetLabel = customPhone == null && primary != null
          ? primary.name
          : 'el contacto configurado';
      _setDispatchStatus(
        message: 'Mensaje de WhatsApp preparado para $targetLabel.',
        isError: false,
      );
      return null;
    } on AppFailure catch (e) {
      if (_disposed || sessionId != _alertSessionId) return e.message;
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir WhatsApp en este dispositivo.';
      if (_disposed || sessionId != _alertSessionId) return msg;
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<String?> dispatchCallNow({String? customPhone}) async {
    final sessionId = _alertSessionId;
    final primary = _profileController.profile.primaryContact;
    final phone =
        customPhone ?? primary?.phone ?? AppConfig.defaultEmergencyNumber;
    final decision = _dispatchGuard.evaluate(
      targetPhone: phone,
      source: _activeDetectionSource,
      channel: EmergencyDispatchGuard.channelCall,
    );

    if (decision.isDryRun) {
      _countdownTimer?.cancel();
      _stopAlertFeedback();
      _alertCountdownExpired = true;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      _setDispatchStatus(
        message: decision.message,
        isError: false,
        updateContextNotice: true,
      );
      return null;
    }

    if (!decision.allowExternalDispatch) {
      _setDispatchStatus(
        message: decision.message,
        isError: true,
        updateContextNotice: true,
      );
      return decision.message;
    }

    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _alertCountdownExpired = true;
    _safeNotify();
    try {
      await _dispatchService.placeCall(phone);
      if (_disposed || sessionId != _alertSessionId) return null;
      await _logDispatchedOnce(sessionId: sessionId);
      if (_disposed || sessionId != _alertSessionId) return null;
      final statusMsg = decision.isEmergencyNumber
          ? decision.message
          : (customPhone == null && primary != null
                ? 'Marcador abierto para llamar a ${primary.name}.'
                : 'Marcador telefónico abierto.');
      _setDispatchStatus(message: statusMsg, isError: false);
      return null;
    } on AppFailure catch (e) {
      if (_disposed || sessionId != _alertSessionId) return e.message;
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir el marcador telefónico.';
      if (_disposed || sessionId != _alertSessionId) return msg;
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<void> _logDispatchedOnce({int? sessionId}) async {
    if (_disposed ||
        !_hasActiveAlert ||
        _alertLoggedAsDispatched ||
        _activeAssessment == null) {
      return;
    }
    if (sessionId != null && sessionId != _alertSessionId) return;

    final assessment = _activeAssessment!;
    final incidentId = _dispatchedIncidentId ?? _nextIncidentId();
    _dispatchedIncidentId = incidentId;
    _alertLoggedAsDispatched = true;

    await _upsertIncidentSafely(
      _buildIncidentRecord(
        id: incidentId,
        assessment: assessment,
        outcome: IncidentOutcome.dispatched,
        location: _alertLocation,
        nearestHospital: _alertNearestHospital,
      ),
    );
  }

  Future<void> _syncDispatchedIncidentContext(int sessionId) async {
    if (_disposed ||
        !_hasActiveAlert ||
        sessionId != _alertSessionId ||
        !_alertLoggedAsDispatched ||
        _dispatchedIncidentId == null ||
        _activeAssessment == null) {
      return;
    }

    await _upsertIncidentSafely(
      _buildIncidentRecord(
        id: _dispatchedIncidentId,
        assessment: _activeAssessment!,
        outcome: IncidentOutcome.dispatched,
        location: _alertLocation,
        nearestHospital: _alertNearestHospital,
      ),
    );
  }

  Future<void> _recordIncidentSafely(IncidentRecord record) async {
    try {
      await _historyController.recordIncident(record);
    } catch (e) {
      debugPrint('Error al guardar incidente en historial: $e');
    }
  }

  Future<void> _upsertIncidentSafely(IncidentRecord record) async {
    try {
      await _historyController.upsertIncident(record);
    } catch (e) {
      debugPrint('Error al actualizar incidente en historial: $e');
    }
  }

  String _nextIncidentId() {
    _incidentIdSequence++;
    return '${DateTime.now().microsecondsSinceEpoch}-$_incidentIdSequence';
  }

  IncidentRecord _buildIncidentRecord({
    String? id,
    required CrashAssessment assessment,
    required IncidentOutcome outcome,
    LocationSnapshot? location,
    HealthFacility? nearestHospital,
  }) {
    return IncidentRecord(
      id: id ?? _nextIncidentId(),
      timestamp: assessment.timestamp,
      severity: assessment.severity,
      severityScore: assessment.severityScore,
      peakGForce: assessment.peakGForce,
      peakAngularVelocity: assessment.peakAngularVelocity,
      outcome: outcome,
      reason: assessment.reason,
      latitude: location?.latitude,
      longitude: location?.longitude,
      address: location?.address,
      nearestHospitalName: nearestHospital?.name,
      isSimulated: assessment.isSimulated,
      source: assessment.source,
    );
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _monitorSessionId++;
    _alertSessionId++;
    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _sensorService.gyroscopeAvailability?.removeListener(
      _onGyroscopeAvailabilityChanged,
    );
    _profileController.removeListener(_onProfileChanged);
    final sub = _sensorSub;
    _sensorSub = null;
    final locSub = _locationSpeedSub;
    _locationSpeedSub = null;
    _liveSpeedMps = null;
    _isMonitoring = false;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    if (locSub != null) {
      unawaited(locSub.cancel());
    }
    super.dispose();
  }
}
