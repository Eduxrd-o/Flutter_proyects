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
  })  : _alertFeedbackService =
            alertFeedbackService ?? DeviceAlertFeedbackService(),
        _engine = engine ?? CrashDetectionEngine(),
        _dispatchGuard = dispatchGuard ?? const EmergencyDispatchGuard();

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

  StreamSubscription<SensorSample>? _sensorSub;
  Timer? _countdownTimer;

  bool _isMonitoring = false;
  bool _sensorUnavailable = false;
  String? _sensorWarning;
  double _currentGForce = 1.0;
  double _peakSessionGForce = 1.0;
  double _currentAngularVelocity = 0.0;
  DateTime _lastUiSampleUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  // Estado de alerta activa (cuenta regresiva / despacho SOS).
  bool _hasActiveAlert = false;
  bool _alertCountdownExpired = false;
  bool _alertLoggedAsDispatched = false;
  int _remainingSeconds = 15;
  int _totalCountdownSeconds = 15;
  CrashAssessment? _activeAssessment;
  LocationSnapshot? _alertLocation;
  HealthFacility? _alertNearestHospital;
  bool _isEnrichingContext = false;
  String? _contextNotice;
  String? _dispatchStatusMessage;
  bool _hasDispatchError = false;

  // Estado de advertencias moderadas o falsos positivos filtrados.
  CrashAssessment? _pendingModerateWarning;
  String? _lastStatusFeedback;

  bool _disposed = false;

  bool get isMonitoring => _isMonitoring;
  bool get sensorUnavailable => _sensorUnavailable;
  bool get gyroscopeAvailable => _sensorService.gyroscopeAvailable;
  String? get sensorWarning => _sensorWarning;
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
  String? get dispatchStatusMessage => _dispatchStatusMessage;
  bool get hasDispatchError => _hasDispatchError;

  CrashAssessment? get pendingModerateWarning => _pendingModerateWarning;
  String? get lastStatusFeedback => _lastStatusFeedback;

  String get currentSosMessage => SosMessageBuilder.build(
        profile: _profileController.profile,
        assessment: _activeAssessment,
        location: _alertLocation,
        nearestHospital: _alertNearestHospital,
      );

  void setSensitivityProfile(SensitivityProfile profile) {
    _engine.updateProfile(profile);
    _lastStatusFeedback =
        'Perfil actualizado a ${profile.label} (umbral ${profile.gThreshold.toStringAsFixed(1)} G).';
    _safeNotify();
  }

  void startMonitoring() {
    if (_isMonitoring) return;
    _sensorUnavailable = false;
    _sensorWarning = null;
    _peakSessionGForce = 1.0;
    _engine.reset();

    _sensorSub = _sensorService.watchSensors().listen(
      _onSensorSample,
      onError: (Object err) {
        _sensorUnavailable = true;
        _isMonitoring = false;
        _sensorWarning = err is AppFailure
            ? err.message
            : const SensorUnavailableFailure().message;
        _safeNotify();
      },
    );

    _isMonitoring = true;
    _lastStatusFeedback = 'Monitoreo activo con acelerómetro y giroscopio.';
    _safeNotify();
  }

  Future<void> stopMonitoring() async {
    await _sensorSub?.cancel();
    _sensorSub = null;
    _isMonitoring = false;
    _engine.reset();
    _lastStatusFeedback = 'Monitoreo pausado por el usuario.';
    _safeNotify();
  }

  void toggleMonitoring() {
    if (_isMonitoring) {
      stopMonitoring();
    } else {
      startMonitoring();
    }
  }

  void _onSensorSample(SensorSample sample) {
    _currentGForce = sample.gForce;
    _currentAngularVelocity = sample.angularVelocity;
    _peakSessionGForce = math.max(_peakSessionGForce, sample.gForce);

    if (!_hasActiveAlert) {
      final assessment = _engine.processSample(sample);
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
      _historyController.recordIncident(
        _buildIncidentRecord(
          assessment: assessment,
          outcome: IncidentOutcome.falsePositiveFiltered,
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
      _historyController.recordIncident(
        _buildIncidentRecord(
          assessment: assessment,
          outcome: IncidentOutcome.warningLogged,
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
      SensorSample(ax: 0, ay: 0, az: 9.8, gx: 0.1, gy: 0.1, gz: 0.0, timestamp: t0, speedMetersPerSecond: 9.5),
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
    final gTarget = _engine.profile.gThreshold * 1.05 * SensorSample.standardGravity;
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
    final gTarget = _engine.profile.gThreshold * 1.15 * SensorSample.standardGravity;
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

    _hasActiveAlert = true;
    _alertCountdownExpired = false;
    _alertLoggedAsDispatched = false;
    _activeAssessment = assessment;
    _totalCountdownSeconds = configuredSeconds;
    _remainingSeconds = configuredSeconds;
    _alertLocation = null;
    _alertNearestHospital = null;
    _contextNotice = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _safeNotify();

    unawaited(_alertFeedbackService.setKeepScreenOn(true));
    _triggerAlertFeedback();
    _enrichAlertContext();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed || !_hasActiveAlert) {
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
        _onCountdownExpired();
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
    _isEnrichingContext = true;
    _contextNotice = 'Obteniendo ubicación GPS y centro médico más cercano...';
    _safeNotify();

    try {
      final location = await _locationService.getCurrentLocation();
      if (_disposed || !_hasActiveAlert) return;
      _alertLocation = location;
      _contextNotice = location.isCached
          ? 'Usando última ubicación GPS conocida. Consultando dirección...'
          : 'GPS fijado. Consultando dirección y hospital más cercano...';
      _safeNotify();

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

      if (_disposed || !_hasActiveAlert) return;
      final address = results[0] as String?;
      final facilities = results[1] as List<HealthFacility>;

      if (address != null && address.isNotEmpty) {
        _alertLocation = location.copyWith(address: address);
      }
      if (facilities.isNotEmpty) {
        _alertNearestHospital = facilities.first;
      }

      if (address == null && facilities.isEmpty) {
        _contextNotice =
            'Sin acceso a internet: el SOS incluirá tus coordenadas GPS exactas.';
      } else {
        _contextNotice = null;
      }
    } on AppFailure catch (e) {
      _contextNotice =
          '${e.message} Aun así puedes enviar la alerta SOS de inmediato.';
    } catch (_) {
      _contextNotice =
          'No se pudo resolver la ubicación; el SOS puede enviarse manualmente.';
    } finally {
      _isEnrichingContext = false;
      _safeNotify();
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

  Future<void> _onCountdownExpired() async {
    await _logDispatchedOnce();
    final primary = _profileController.profile.primaryContact;
    final source = _activeDetectionSource;

    if (primary != null) {
      final decision = _dispatchGuard.evaluate(
        targetPhone: primary.phone,
        source: source,
        channel: EmergencyDispatchGuard.channelSms,
      );
      if (decision.isDryRun) {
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
        _setDispatchStatus(
          message: 'SMS preparado para ${primary.name}.',
          isError: false,
        );
      } on AppFailure catch (e) {
        _setDispatchStatus(
          message: e.message,
          isError: true,
          updateContextNotice: true,
        );
      } catch (_) {
        _setDispatchStatus(
          message:
              'No se pudo abrir la app de SMS automáticamente. Usa los botones manuales.',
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
      _setDispatchStatus(
        message: decision.message,
        isError: false,
      );
    } on AppFailure catch (e) {
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
    } catch (_) {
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
    _hasActiveAlert = false;
    _alertCountdownExpired = false;
    _activeAssessment = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _lastStatusFeedback = 'Alerta SOS cancelada: confirmaste que estás bien.';
    _safeNotify();

    if (assessment != null) {
      await _historyController.recordIncident(
        _buildIncidentRecord(
          assessment: assessment,
          outcome: IncidentOutcome.cancelledByUser,
        ),
      );
    }
  }

  void closeDispatchedAlert() {
    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _hasActiveAlert = false;
    _alertCountdownExpired = false;
    _activeAssessment = null;
    _dispatchStatusMessage = null;
    _hasDispatchError = false;
    _safeNotify();
  }

  Future<String?> dispatchSmsNow({String? customPhone}) async {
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
      await _logDispatchedOnce();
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
    await _logDispatchedOnce();
    _safeNotify();
    try {
      await _dispatchService.sendSms(
        phoneNumber: phone,
        message: currentSosMessage,
      );
      final targetLabel = customPhone == null && primary != null
          ? primary.name
          : 'el contacto configurado';
      _setDispatchStatus(
        message: 'SMS preparado para $targetLabel.',
        isError: false,
      );
      return null;
    } on AppFailure catch (e) {
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir la aplicación de mensajes SMS.';
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<String?> dispatchWhatsAppNow({String? customPhone}) async {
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
      await _logDispatchedOnce();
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
    await _logDispatchedOnce();
    _safeNotify();
    try {
      await _dispatchService.sendWhatsApp(
        phoneNumber: phone!,
        message: currentSosMessage,
      );
      final targetLabel = customPhone == null && primary != null
          ? primary.name
          : 'el contacto configurado';
      _setDispatchStatus(
        message: 'Mensaje de WhatsApp preparado para $targetLabel.',
        isError: false,
      );
      return null;
    } on AppFailure catch (e) {
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir WhatsApp en este dispositivo.';
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<String?> dispatchCallNow({String? customPhone}) async {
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
      await _logDispatchedOnce();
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
    await _logDispatchedOnce();
    _safeNotify();
    try {
      await _dispatchService.placeCall(phone);
      final statusMsg = decision.isEmergencyNumber
          ? decision.message
          : (customPhone == null && primary != null
              ? 'Marcador abierto para llamar a ${primary.name}.'
              : 'Marcador telefónico abierto.');
      _setDispatchStatus(message: statusMsg, isError: false);
      return null;
    } on AppFailure catch (e) {
      _setDispatchStatus(
        message: e.message,
        isError: true,
        updateContextNotice: true,
      );
      return e.message;
    } catch (_) {
      const msg = 'No se pudo abrir el marcador telefónico.';
      _setDispatchStatus(
        message: msg,
        isError: true,
        updateContextNotice: true,
      );
      return msg;
    }
  }

  Future<void> _logDispatchedOnce() async {
    if (_alertLoggedAsDispatched || _activeAssessment == null) return;
    _alertLoggedAsDispatched = true;
    await _historyController.recordIncident(
      _buildIncidentRecord(
        assessment: _activeAssessment!,
        outcome: IncidentOutcome.dispatched,
      ),
    );
  }

  IncidentRecord _buildIncidentRecord({
    required CrashAssessment assessment,
    required IncidentOutcome outcome,
  }) {
    return IncidentRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      timestamp: assessment.timestamp,
      severity: assessment.severity,
      severityScore: assessment.severityScore,
      peakGForce: assessment.peakGForce,
      peakAngularVelocity: assessment.peakAngularVelocity,
      outcome: outcome,
      reason: assessment.reason,
      latitude: _alertLocation?.latitude,
      longitude: _alertLocation?.longitude,
      address: _alertLocation?.address,
      nearestHospitalName: _alertNearestHospital?.name,
      isSimulated: assessment.isSimulated,
    );
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    _stopAlertFeedback();
    _sensorSub?.cancel();
    super.dispose();
  }
}
