enum CrashSeverity {
  low('Leve'),
  moderate('Moderado'),
  critical('Crítico');

  const CrashSeverity(this.label);

  final String label;

  static CrashSeverity fromName(String? name) {
    return CrashSeverity.values.firstWhere(
      (s) => s.name == name,
      orElse: () => CrashSeverity.low,
    );
  }
}

enum DetectionSource {
  automatic('Detección automática'),
  manual('Activación manual'),
  simulated('Simulacro de laboratorio');

  const DetectionSource(this.label);

  final String label;

  static DetectionSource? tryFromName(String? name) {
    if (name == null) return null;
    for (final value in DetectionSource.values) {
      if (value.name == name) return value;
    }
    return null;
  }
}

/// Desglose explicable de los factores que componen el puntaje de severidad.
class CrashScoreBreakdown {
  const CrashScoreBreakdown({
    required this.impactPoints,
    required this.rotationPoints,
    required this.stillnessPoints,
    required this.speedDropPoints,
    required this.posturePoints,
    required this.movementPenalty,
    required this.orientationChangeDeg,
    required this.freeFallDetected,
    required this.gyroscopeUsed,
  });

  final double impactPoints;
  final double rotationPoints;
  final double stillnessPoints;
  final double speedDropPoints;
  final double posturePoints;
  final double movementPenalty;
  final double orientationChangeDeg;
  final bool freeFallDetected;
  final bool gyroscopeUsed;

  double get rawScore =>
      impactPoints +
      rotationPoints +
      stillnessPoints +
      speedDropPoints +
      posturePoints -
      movementPenalty;

  int get totalScore => rawScore.round().clamp(0, 100);
}

/// Resultado generado por la regla de negocio `CrashDetectionEngine`.
class CrashAssessment {
  const CrashAssessment({
    required this.severityScore,
    required this.severity,
    required this.peakGForce,
    required this.peakAngularVelocity,
    required this.postImpactStillness,
    required this.isFalsePositiveFiltered,
    required this.reason,
    required this.timestamp,
    bool isSimulated = false,
    DetectionSource? source,
    this.scoreBreakdown,
  }) : source =
           source ??
           (isSimulated
               ? DetectionSource.simulated
               : DetectionSource.automatic),
       isSimulated = isSimulated || source == DetectionSource.simulated;

  final int severityScore; // 0..100
  final CrashSeverity severity;
  final double peakGForce;
  final double peakAngularVelocity;
  final bool postImpactStillness;
  final bool isFalsePositiveFiltered;
  final String reason;
  final DateTime timestamp;
  final bool isSimulated;
  final DetectionSource source;
  final CrashScoreBreakdown? scoreBreakdown;

  bool get triggersSosCountdown =>
      !isFalsePositiveFiltered && severity == CrashSeverity.critical;
}
