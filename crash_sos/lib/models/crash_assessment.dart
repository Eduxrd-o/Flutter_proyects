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
  })  : source = source ??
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

  bool get triggersSosCountdown =>
      !isFalsePositiveFiltered && severity == CrashSeverity.critical;
}
