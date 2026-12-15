import 'package:crash_sos/domain/crash_detection_engine.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CrashDetectionEngine', () {
    test('detects critical crash with high G, rotation, and post-impact stillness', () {
      final engine = CrashDetectionEngine(profile: SensitivityProfile.bikeMoto);
      final t0 = DateTime(2026, 12, 14, 10, 0, 0);

      final samples = <SensorSample>[
        SensorSample(
          ax: 0,
          ay: 0,
          az: 9.8,
          gx: 0.1,
          gy: 0.0,
          gz: 0.0,
          timestamp: t0,
          speedMetersPerSecond: 10.0,
        ),
        // Pico fuerte ~5.1 G + giroscopio elevado
        SensorSample(
          ax: 38.0,
          ay: -25.0,
          az: 20.0,
          gx: 4.2,
          gy: 3.5,
          gz: -2.0,
          timestamp: t0.add(const Duration(milliseconds: 100)),
          speedMetersPerSecond: 1.5,
        ),
        // Ventana post-impacto de 2.5 s con inmovilidad (~1 G estable)
        for (int i = 1; i <= 6; i++)
          SensorSample(
            ax: 0.3,
            ay: 9.7,
            az: 0.2,
            gx: 0.05,
            gy: 0.05,
            gz: 0.02,
            timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
            speedMetersPerSecond: 0.0,
          ),
      ];

      final result = engine.evaluateSequence(samples);

      expect(result, isNotNull);
      expect(result!.severity, CrashSeverity.critical);
      expect(result.severityScore, greaterThanOrEqualTo(70));
      expect(result.postImpactStillness, isTrue);
      expect(result.isFalsePositiveFiltered, isFalse);
      expect(result.triggersSosCountdown, isTrue);
    });

    test('filters false positive when user continues moving normally after mild peak', () {
      final engine = CrashDetectionEngine(profile: SensitivityProfile.bikeMoto);
      final t0 = DateTime(2026, 12, 14, 10, 5, 0);

      final samples = <SensorSample>[
        // Pico justo por encima de 2.8 G (~3.1 G)
        SensorSample(
          ax: 30.0,
          ay: 4.0,
          az: 3.0,
          gx: 2.0,
          gy: 1.2,
          gz: 0.8,
          timestamp: t0,
        ),
        // Movimiento activo continuo posterior (caminando/guardando en bolsillo)
        for (int i = 1; i <= 6; i++)
          SensorSample(
            ax: i.isEven ? 6.0 : -5.5,
            ay: 12.5,
            az: 4.0,
            gx: 1.8,
            gy: 1.4,
            gz: 1.2,
            timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
          ),
      ];

      final result = engine.evaluateSequence(samples);

      expect(result, isNotNull);
      expect(result!.isFalsePositiveFiltered, isTrue);
      expect(result.severity, CrashSeverity.low);
      expect(result.triggersSosCountdown, isFalse);
    });

    test('classifies moderate impact without triggering automatic critical countdown', () {
      final engine = CrashDetectionEngine(profile: SensitivityProfile.bikeMoto);
      final t0 = DateTime(2026, 12, 14, 10, 10, 0);

      final samples = <SensorSample>[
        SensorSample(
          ax: 29.0,
          ay: 2.0,
          az: 2.0,
          gx: 1.6,
          gy: 1.2,
          gz: 0.6,
          timestamp: t0,
        ),
        for (int i = 1; i <= 6; i++)
          SensorSample(
            ax: 1.4,
            ay: 9.6,
            az: 0.6,
            gx: 0.4,
            gy: 0.35,
            gz: 0.3,
            timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
          ),
      ];

      final result = engine.evaluateSequence(samples);

      expect(result, isNotNull);
      expect(result!.severity, CrashSeverity.moderate);
      expect(result.triggersSosCountdown, isFalse);
      expect(result.isFalsePositiveFiltered, isFalse);
    });

    test('respects sensitivity profile threshold (car ignores 2.5 G while personalFall triggers)', () {
      final t0 = DateTime(2026, 12, 14, 10, 15, 0);
      final sample25G = SensorSample(
        ax: 24.5, // ~2.5 G
        ay: 0,
        az: 0,
        gx: 3.5,
        gy: 2.0,
        gz: 1.0,
        timestamp: t0,
      );

      final carEngine = CrashDetectionEngine(profile: SensitivityProfile.car);
      carEngine.processSample(sample25G);
      expect(carEngine.phase, DetectionPhase.monitoring);

      final fallEngine = CrashDetectionEngine(
        profile: SensitivityProfile.personalFall,
      );
      fallEngine.processSample(sample25G);
      expect(fallEngine.phase, DetectionPhase.verifyingPostImpact);
    });
  });
}
