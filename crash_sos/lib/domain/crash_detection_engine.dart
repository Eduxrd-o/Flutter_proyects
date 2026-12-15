import 'dart:math' as math;

import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/models/sensor_sample.dart';

enum DetectionPhase {
  monitoring,
  verifyingPostImpact,
}

/// Regla de negocio propia: Motor multi-sensor de detección y clasificación
/// de impactos con ventana post-impacto anti-falsos positivos.
class CrashDetectionEngine {
  CrashDetectionEngine({
    this._profile = SensitivityProfile.bikeMoto,
    this.verificationWindow = const Duration(milliseconds: 2500),
    this.shockSettleDuration = const Duration(milliseconds: 500),
    this.cooldownDuration = const Duration(seconds: 4),
  });

  final Duration verificationWindow;
  final Duration shockSettleDuration;
  final Duration cooldownDuration;

  SensitivityProfile _profile;
  DetectionPhase _phase = DetectionPhase.monitoring;

  DateTime? _impactTimestamp;
  DateTime? _lastAssessmentTimestamp;
  double _peakGForce = 0.0;
  double _peakAngularVelocity = 0.0;
  double? _preImpactSpeed;
  double? _lastSpeed;
  final List<SensorSample> _postImpactSamples = [];

  SensitivityProfile get profile => _profile;
  DetectionPhase get phase => _phase;

  void updateProfile(SensitivityProfile newProfile) {
    _profile = newProfile;
  }

  void reset() {
    _phase = DetectionPhase.monitoring;
    _impactTimestamp = null;
    _peakGForce = 0.0;
    _peakAngularVelocity = 0.0;
    _preImpactSpeed = null;
    _postImpactSamples.clear();
  }

  /// Procesa una muestra de sensores en tiempo real.
  /// Retorna un [CrashAssessment] cuando concluye la ventana de verificación
  /// post-impacto; de lo contrario retorna `null`.
  CrashAssessment? processSample(
    SensorSample sample, {
    bool isSimulated = false,
  }) {
    if (sample.speedMetersPerSecond != null &&
        _phase == DetectionPhase.monitoring) {
      _lastSpeed = sample.speedMetersPerSecond;
    }

    // Evita múltiples disparos consecutivos por el mismo evento.
    if (!isSimulated &&
        _phase == DetectionPhase.monitoring &&
        _lastAssessmentTimestamp != null &&
        sample.timestamp.difference(_lastAssessmentTimestamp!) <
            cooldownDuration) {
      return null;
    }

    if (_phase == DetectionPhase.monitoring) {
      if (sample.gForce >= _profile.gThreshold) {
        _phase = DetectionPhase.verifyingPostImpact;
        _impactTimestamp = sample.timestamp;
        _peakGForce = sample.gForce;
        _peakAngularVelocity = sample.angularVelocity;
        _preImpactSpeed = _lastSpeed;
        _postImpactSamples
          ..clear()
          ..add(sample);
      }
      return null;
    }

    // Fase 2: Verificación post-impacto.
    _peakGForce = math.max(_peakGForce, sample.gForce);
    _peakAngularVelocity = math.max(_peakAngularVelocity, sample.angularVelocity);
    _postImpactSamples.add(sample);

    final elapsed = sample.timestamp.difference(_impactTimestamp!);
    if (elapsed < verificationWindow) {
      return null;
    }

    final assessment = _finalizeAssessment(
      now: sample.timestamp,
      isSimulated: isSimulated,
    );
    _lastAssessmentTimestamp = sample.timestamp;
    reset();
    return assessment;
  }

  /// Evalúa una secuencia completa de muestras (útil para simulaciones y pruebas).
  CrashAssessment? evaluateSequence(
    List<SensorSample> samples, {
    bool isSimulated = false,
  }) {
    reset();
    CrashAssessment? result;
    for (final sample in samples) {
      final assessed = processSample(sample, isSimulated: isSimulated);
      if (assessed != null) {
        result = assessed;
        break;
      }
    }
    return result;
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
      meanGDeviation = analysisSamples
              .map((s) => (s.gForce - 1.0).abs())
              .reduce((a, b) => a + b) /
          analysisSamples.length;
      meanAngularPost = analysisSamples
              .map((s) => s.angularVelocity)
              .reduce((a, b) => a + b) /
          analysisSamples.length;
      for (final s in analysisSamples.reversed) {
        if (s.speedMetersPerSecond != null) {
          finalSpeed = s.speedMetersPerSecond;
          break;
        }
      }
    }

    final bool postImpactStillness =
        meanGDeviation <= 0.22 && meanAngularPost <= 0.85;
    final bool continuedNormalMotion =
        meanGDeviation >= 0.30 || meanAngularPost >= 1.35;
    final bool suddenSpeedDrop = _preImpactSpeed != null &&
        _preImpactSpeed! >= 5.0 &&
        finalSpeed != null &&
        finalSpeed <= 1.2;

    // Cálculo ponderado de severidad (0..100).
    final double gRatio = _peakGForce / _profile.gThreshold;
    final double impactPoints = ((gRatio - 0.5) * 34.0).clamp(0.0, 52.0);

    final double gyroRatio =
        _peakAngularVelocity / _profile.gyroThresholdRadPerSec;
    final double rotationPoints = (gyroRatio * 18.0).clamp(0.0, 24.0);

    final double stillnessPoints = postImpactStillness ? 20.0 : 0.0;
    final double speedDropPoints = suddenSpeedDrop ? 10.0 : 0.0;

    bool isFalsePositiveFiltered = false;
    double penalty = 0.0;
    if (!postImpactStillness &&
        continuedNormalMotion &&
        _peakGForce < _profile.gThreshold * 1.85) {
      isFalsePositiveFiltered = true;
      penalty = 42.0;
    }

    final int score = (impactPoints +
            rotationPoints +
            stillnessPoints +
            speedDropPoints -
            penalty)
        .round()
        .clamp(0, 100);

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
    );
  }

  String _buildReason({
    required CrashSeverity severity,
    required bool isFalsePositiveFiltered,
    required bool postImpactStillness,
    required bool suddenSpeedDrop,
  }) {
    if (isFalsePositiveFiltered) {
      return 'Pico de ${_peakGForce.toStringAsFixed(1)} G descartado: se detectó movimiento normal continuo posterior (posible falso positivo).';
    }
    final factors = <String>[
      'impacto de ${_peakGForce.toStringAsFixed(1)} G',
      if (_peakAngularVelocity >= _profile.gyroThresholdRadPerSec * 0.8)
        'rotación brusca (${_peakAngularVelocity.toStringAsFixed(1)} rad/s)',
      if (postImpactStillness) 'inmovilidad post-impacto',
      if (suddenSpeedDrop) 'frenado súbito por GPS',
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
