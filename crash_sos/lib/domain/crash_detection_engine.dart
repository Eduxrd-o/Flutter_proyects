import 'dart:math' as math;

import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/models/sensor_sample.dart';

enum DetectionPhase { monitoring, verifyingPostImpact }

/// Regla de negocio propia: Motor multi-sensor de detección y clasificación
/// de impactos con pre-buffer de caída/postura, ventana post-impacto
/// anti-falsos positivos y reponderación adaptativa sin giroscopio.
class CrashDetectionEngine {
  CrashDetectionEngine({
    this._profile = SensitivityProfile.bikeMoto,
    this.verificationWindow = const Duration(milliseconds: 2500),
    this.shockSettleDuration = const Duration(milliseconds: 500),
    this.cooldownDuration = const Duration(seconds: 4),
    this.preImpactBufferDuration = const Duration(milliseconds: 1500),
    this.speedSampleTtl = const Duration(seconds: 10),
    this.maxVerificationSpan = const Duration(seconds: 15),
    this.minPostImpactSamples = 3,
    this.gyroscopeAvailable = true,
  });

  static const double freeFallThresholdG = 0.45;
  static const int _maxPreImpactBufferSamples = 120;

  final Duration verificationWindow;
  final Duration shockSettleDuration;
  final Duration cooldownDuration;
  final Duration preImpactBufferDuration;
  final Duration speedSampleTtl;
  final Duration maxVerificationSpan;
  final int minPostImpactSamples;

  SensitivityProfile _profile;
  bool gyroscopeAvailable;
  DetectionPhase _phase = DetectionPhase.monitoring;

  DateTime? _impactTimestamp;
  DateTime? _lastAssessmentTimestamp;
  double _peakGForce = 0.0;
  double _peakAngularVelocity = 0.0;
  double? _preImpactSpeed;
  double? _lastSpeed;
  DateTime? _lastSpeedTimestamp;

  final List<SensorSample> _preImpactBuffer = [];
  List<SensorSample> _preImpactSnapshot = const [];
  final List<SensorSample> _postImpactSamples = [];

  SensitivityProfile get profile => _profile;
  DetectionPhase get phase => _phase;

  void updateProfile(SensitivityProfile newProfile) {
    _profile = newProfile;
  }

  void _resetVerificationState() {
    _phase = DetectionPhase.monitoring;
    _impactTimestamp = null;
    _peakGForce = 0.0;
    _peakAngularVelocity = 0.0;
    _preImpactSpeed = null;
    _preImpactSnapshot = const [];
    _postImpactSamples.clear();
  }

  void reset() {
    _resetVerificationState();
    _preImpactBuffer.clear();
    _lastSpeed = null;
    _lastSpeedTimestamp = null;
    _lastAssessmentTimestamp = null;
  }

  /// Procesa una muestra de sensores en tiempo real.
  /// Retorna un [CrashAssessment] cuando concluye la ventana de verificación
  /// post-impacto; de lo contrario retorna `null`.
  CrashAssessment? processSample(
    SensorSample sample, {
    bool isSimulated = false,
  }) {
    if (!_isValidSample(sample)) {
      return null;
    }

    if (_phase == DetectionPhase.monitoring) {
      // Si el reloj retrocedió, limpia marcas temporales inconsistentes.
      if (_lastAssessmentTimestamp != null &&
          sample.timestamp.isBefore(_lastAssessmentTimestamp!)) {
        _lastAssessmentTimestamp = null;
      }
      if (_lastSpeedTimestamp != null &&
          sample.timestamp.isBefore(_lastSpeedTimestamp!)) {
        _lastSpeed = null;
        _lastSpeedTimestamp = null;
      }
      if (_preImpactBuffer.isNotEmpty &&
          sample.timestamp.isBefore(_preImpactBuffer.last.timestamp)) {
        _preImpactBuffer.clear();
      }

      final bool inCooldown =
          !isSimulated &&
          _lastAssessmentTimestamp != null &&
          sample.timestamp.difference(_lastAssessmentTimestamp!) <
              cooldownDuration;

      if (!inCooldown && sample.gForce >= _profile.gThreshold) {
        _phase = DetectionPhase.verifyingPostImpact;
        _impactTimestamp = sample.timestamp;
        _peakGForce = sample.gForce;
        _peakAngularVelocity = gyroscopeAvailable
            ? sample.angularVelocity
            : 0.0;

        if (_lastSpeed != null && _lastSpeedTimestamp != null) {
          final speedAge = sample.timestamp.difference(_lastSpeedTimestamp!);
          _preImpactSpeed = (!speedAge.isNegative && speedAge <= speedSampleTtl)
              ? _lastSpeed
              : null;
        } else {
          _preImpactSpeed = null;
        }

        _preImpactSnapshot = _preImpactBuffer
            .where((s) {
              final age = sample.timestamp.difference(s.timestamp);
              return !age.isNegative && age <= preImpactBufferDuration;
            })
            .toList(growable: false);

        _postImpactSamples
          ..clear()
          ..add(sample);
        return null;
      }

      // Almacena velocidad y ventana circular pre-impacto solo en monitoreo normal.
      final speed = sample.speedMetersPerSecond;
      if (speed != null && speed >= 0.0) {
        _lastSpeed = speed;
        _lastSpeedTimestamp = sample.timestamp;
      }
      _appendToPreImpactBuffer(sample);
      return null;
    }

    // Fase 2: Verificación post-impacto.
    final impactTime = _impactTimestamp;
    if (impactTime == null) {
      _resetVerificationState();
      return null;
    }

    final elapsed = sample.timestamp.difference(impactTime);
    final lastTimestamp = _postImpactSamples.isNotEmpty
        ? _postImpactSamples.last.timestamp
        : impactTime;

    // Si el reloj retrocede o el intervalo supera el máximo razonable, reinicia limpiamente.
    if (elapsed.isNegative ||
        sample.timestamp.isBefore(lastTimestamp) ||
        elapsed > maxVerificationSpan) {
      _resetVerificationState();
      _preImpactBuffer.clear();
      return null;
    }

    _peakGForce = math.max(_peakGForce, sample.gForce);
    if (gyroscopeAvailable) {
      _peakAngularVelocity = math.max(
        _peakAngularVelocity,
        sample.angularVelocity,
      );
    }
    _postImpactSamples.add(sample);

    if (elapsed < verificationWindow) {
      return null;
    }

    final assessment = _finalizeAssessment(
      now: sample.timestamp,
      isSimulated: isSimulated,
    );
    if (!isSimulated) {
      _lastAssessmentTimestamp = sample.timestamp;
    }
    _resetVerificationState();
    _preImpactBuffer.clear();
    return assessment;
  }

  /// Evalúa una secuencia completa de muestras (útil para simulaciones y pruebas).
  CrashAssessment? evaluateSequence(
    List<SensorSample> samples, {
    bool isSimulated = false,
  }) {
    final savedLastAssessment = isSimulated ? _lastAssessmentTimestamp : null;
    reset();
    if (isSimulated) {
      _lastAssessmentTimestamp = savedLastAssessment;
    }

    CrashAssessment? result;
    for (final sample in samples) {
      final assessed = processSample(sample, isSimulated: isSimulated);
      if (assessed != null) {
        result = assessed;
        break;
      }
    }

    if (isSimulated) {
      _resetVerificationState();
      _preImpactBuffer.clear();
      _lastSpeed = null;
      _lastSpeedTimestamp = null;
    }
    return result;
  }

  bool _isValidSample(SensorSample sample) {
    if (!sample.ax.isFinite ||
        !sample.ay.isFinite ||
        !sample.az.isFinite ||
        !sample.gx.isFinite ||
        !sample.gy.isFinite ||
        !sample.gz.isFinite) {
      return false;
    }
    final speed = sample.speedMetersPerSecond;
    if (speed != null && !speed.isFinite) {
      return false;
    }
    return sample.gForce.isFinite && sample.angularVelocity.isFinite;
  }

  void _appendToPreImpactBuffer(SensorSample sample) {
    _preImpactBuffer.add(sample);
    while (_preImpactBuffer.length > 1 &&
        (sample.timestamp.difference(_preImpactBuffer.first.timestamp) >
                preImpactBufferDuration ||
            _preImpactBuffer.length > _maxPreImpactBufferSamples)) {
      _preImpactBuffer.removeAt(0);
    }
  }

  CrashAssessment _finalizeAssessment({
    required DateTime now,
    required bool isSimulated,
  }) {
    final impactTime = _impactTimestamp ?? now;

    // Selecciona las muestras posteriores al choque inicial para analizar
    // si hubo inmovilidad anómala o si el usuario continuó moviéndose con normalidad.
    final settledSamples = _postImpactSamples
        .where((s) => s.timestamp.difference(impactTime) >= shockSettleDuration)
        .toList();

    final analysisSamples = settledSamples.isNotEmpty
        ? settledSamples
        : _postImpactSamples.skip(_postImpactSamples.length ~/ 2).toList();

    double meanGDeviation = 0.0;
    double meanAngularPost = 0.0;
    double? finalSpeed;

    if (analysisSamples.isNotEmpty) {
      meanGDeviation =
          analysisSamples
              .map((s) => (s.gForce - 1.0).abs())
              .reduce((a, b) => a + b) /
          analysisSamples.length;
      meanAngularPost =
          analysisSamples
              .map((s) => s.angularVelocity)
              .reduce((a, b) => a + b) /
          analysisSamples.length;
      for (final s in analysisSamples.reversed) {
        final speed = s.speedMetersPerSecond;
        if (speed != null && speed.isFinite && speed >= 0.0) {
          finalSpeed = speed;
          break;
        }
      }
    }

    final bool hasEnoughPostSamples =
        settledSamples.length >= minPostImpactSamples;
    final bool postImpactStillness =
        hasEnoughPostSamples &&
        meanGDeviation <= 0.22 &&
        (!gyroscopeAvailable || meanAngularPost <= 0.85);
    final bool continuedNormalMotion =
        analysisSamples.isNotEmpty &&
        (meanGDeviation >= 0.30 ||
            (gyroscopeAvailable && meanAngularPost >= 1.35));
    final bool suddenSpeedDrop = _isSuddenSpeedDrop(
      preImpactSpeed: _preImpactSpeed,
      finalSpeed: finalSpeed,
    );

    final bool freeFallDetected = _preImpactSnapshot.any(
      (s) => s.gForce < freeFallThresholdG,
    );
    final _OrientationResult orientation = _computeOrientationChange(
      preSamples: _preImpactSnapshot,
      postSamples: settledSamples.isNotEmpty ? settledSamples : analysisSamples,
    );

    final double gRatio = _peakGForce / _profile.gThreshold;
    final double gyroRatio = gyroscopeAvailable
        ? _peakAngularVelocity / _profile.gyroThresholdRadPerSec
        : 0.0;

    final bool staticPersonalTap =
        _profile == SensitivityProfile.personalFall &&
        orientation.hasReference &&
        orientation.angleDeg < 20.0 &&
        !freeFallDetected &&
        !suddenSpeedDrop &&
        _peakGForce < _profile.gThreshold * 1.75 &&
        (!gyroscopeAvailable || gyroRatio < 0.45);

    final double impactPoints;
    final double rotationPoints;
    final double stillnessPoints;
    final double speedDropPoints;
    final double posturePoints;

    if (gyroscopeAvailable) {
      impactPoints = ((gRatio - 0.5) * 30.0).clamp(0.0, 44.0);
      rotationPoints = (gyroRatio * 18.0).clamp(0.0, 22.0);
      stillnessPoints = postImpactStillness
          ? (staticPersonalTap ? 10.0 : 18.0)
          : 0.0;
      speedDropPoints = suddenSpeedDrop ? 10.0 : 0.0;
      final double anglePts = orientation.hasReference
          ? ((orientation.angleDeg - 20.0) / 40.0 * 8.0).clamp(0.0, 8.0)
          : 0.0;
      final double freeFallPts = freeFallDetected ? 8.0 : 0.0;
      posturePoints = (anglePts + freeFallPts).clamp(0.0, 14.0);
    } else {
      // Sin giroscopio: redistribuye el peso de rotación hacia impacto,
      // inmovilidad, cambio de postura y frenado GPS.
      impactPoints = ((gRatio - 0.35) * 48.0).clamp(0.0, 58.0);
      rotationPoints = 0.0;
      stillnessPoints = postImpactStillness
          ? (staticPersonalTap ? 10.0 : 26.0)
          : 0.0;
      speedDropPoints = suddenSpeedDrop ? 14.0 : 0.0;
      final double anglePts = orientation.hasReference
          ? ((orientation.angleDeg - 20.0) / 40.0 * 10.0).clamp(0.0, 10.0)
          : 0.0;
      final double freeFallPts = freeFallDetected ? 10.0 : 0.0;
      posturePoints = (anglePts + freeFallPts).clamp(0.0, 18.0);
    }

    bool isFalsePositiveFiltered = false;
    double movementPenalty = 0.0;
    if (!postImpactStillness &&
        continuedNormalMotion &&
        _peakGForce < _profile.gThreshold * 1.85) {
      isFalsePositiveFiltered = true;
      movementPenalty = 42.0;
    }

    final breakdown = CrashScoreBreakdown(
      impactPoints: impactPoints,
      rotationPoints: rotationPoints,
      stillnessPoints: stillnessPoints,
      speedDropPoints: speedDropPoints,
      posturePoints: posturePoints,
      movementPenalty: movementPenalty,
      orientationChangeDeg: orientation.angleDeg,
      freeFallDetected: freeFallDetected,
      gyroscopeUsed: gyroscopeAvailable,
    );

    final int score = breakdown.totalScore;

    final CrashSeverity severity;
    if (isFalsePositiveFiltered || score < 40) {
      severity = CrashSeverity.low;
    } else if (score < 70) {
      severity = CrashSeverity.moderate;
    } else {
      severity = CrashSeverity.critical;
    }

    final String reason = _buildReason(
      severity: severity,
      isFalsePositiveFiltered: isFalsePositiveFiltered,
      postImpactStillness: postImpactStillness,
      suddenSpeedDrop: suddenSpeedDrop,
      freeFallDetected: freeFallDetected,
      orientationChangeDeg: orientation.angleDeg,
    );

    return CrashAssessment(
      severityScore: score,
      severity: severity,
      peakGForce: _peakGForce,
      peakAngularVelocity: _peakAngularVelocity,
      postImpactStillness: postImpactStillness,
      isFalsePositiveFiltered: isFalsePositiveFiltered,
      reason: reason,
      timestamp: now,
      isSimulated: isSimulated,
      scoreBreakdown: breakdown,
    );
  }

  bool _isSuddenSpeedDrop({
    required double? preImpactSpeed,
    required double? finalSpeed,
  }) {
    if (preImpactSpeed == null || finalSpeed == null) return false;
    if (!preImpactSpeed.isFinite || !finalSpeed.isFinite) return false;
    if (preImpactSpeed < 0.0 || finalSpeed < 0.0) return false;

    switch (_profile) {
      case SensitivityProfile.car:
        return preImpactSpeed >= 5.0 && finalSpeed <= 1.2;
      case SensitivityProfile.bikeMoto:
        return preImpactSpeed >= 4.0 && finalSpeed <= 1.0;
      case SensitivityProfile.personalFall:
        return preImpactSpeed >= 4.5 && finalSpeed <= 1.0;
    }
  }

  _OrientationResult _computeOrientationChange({
    required List<SensorSample> preSamples,
    required List<SensorSample> postSamples,
  }) {
    if (preSamples.isEmpty || postSamples.isEmpty) {
      return const _OrientationResult(hasReference: false, angleDeg: 0.0);
    }

    // Prioriza muestras cercanas a 1 G para estimar la gravedad previa sin
    // sesgo por la fase de caída libre.
    List<SensorSample> gravityPre = preSamples
        .where((s) => s.gForce >= 0.55 && s.gForce <= 1.6)
        .toList(growable: false);
    if (gravityPre.isEmpty) {
      gravityPre = preSamples
          .where((s) => s.gForce >= freeFallThresholdG)
          .toList(growable: false);
    }
    if (gravityPre.isEmpty) {
      return const _OrientationResult(hasReference: false, angleDeg: 0.0);
    }

    double preX = 0.0;
    double preY = 0.0;
    double preZ = 0.0;
    for (final s in gravityPre) {
      preX += s.ax;
      preY += s.ay;
      preZ += s.az;
    }
    preX /= gravityPre.length;
    preY /= gravityPre.length;
    preZ /= gravityPre.length;

    double postX = 0.0;
    double postY = 0.0;
    double postZ = 0.0;
    for (final s in postSamples) {
      postX += s.ax;
      postY += s.ay;
      postZ += s.az;
    }
    postX /= postSamples.length;
    postY /= postSamples.length;
    postZ /= postSamples.length;

    final double normPre = math.sqrt(preX * preX + preY * preY + preZ * preZ);
    final double normPost = math.sqrt(
      postX * postX + postY * postY + postZ * postZ,
    );
    if (normPre < 1e-3 || normPost < 1e-3) {
      return const _OrientationResult(hasReference: false, angleDeg: 0.0);
    }

    final double dot = preX * postX + preY * postY + preZ * postZ;
    final double cosTheta = (dot / (normPre * normPost)).clamp(-1.0, 1.0);
    final double angleDeg = math.acos(cosTheta) * (180.0 / math.pi);
    return _OrientationResult(
      hasReference: true,
      angleDeg: angleDeg.isFinite ? angleDeg : 0.0,
    );
  }

  String _buildReason({
    required CrashSeverity severity,
    required bool isFalsePositiveFiltered,
    required bool postImpactStillness,
    required bool suddenSpeedDrop,
    required bool freeFallDetected,
    required double orientationChangeDeg,
  }) {
    if (isFalsePositiveFiltered) {
      return 'Pico de ${_peakGForce.toStringAsFixed(1)} G descartado: se detectó movimiento normal continuo posterior (posible falso positivo).';
    }
    final factors = <String>[
      'impacto de ${_peakGForce.toStringAsFixed(1)} G',
      if (freeFallDetected) 'caída libre previa',
      if (gyroscopeAvailable &&
          _peakAngularVelocity >= _profile.gyroThresholdRadPerSec * 0.8)
        'rotación brusca (${_peakAngularVelocity.toStringAsFixed(1)} rad/s)',
      if (orientationChangeDeg >= 45.0)
        'cambio de postura (${orientationChangeDeg.round()}°)',
      if (postImpactStillness) 'inmovilidad post-impacto',
      if (suddenSpeedDrop) 'frenado súbito por GPS',
      if (!gyroscopeAvailable) 'modo solo acelerómetro',
    ];
    final joined = factors.join(', ');
    switch (severity) {
      case CrashSeverity.critical:
        return 'Riesgo crítico confirmado: $joined.';
      case CrashSeverity.moderate:
        return 'Impacto moderado detectado: $joined. Se recomienda verificar estado.';
      case CrashSeverity.low:
        return 'Evento leve registrado: $joined.';
    }
  }
}

class _OrientationResult {
  const _OrientationResult({
    required this.hasReference,
    required this.angleDeg,
  });

  final bool hasReference;
  final double angleDeg;
}
