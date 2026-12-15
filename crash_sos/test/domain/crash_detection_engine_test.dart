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

    test('ignores NaN and non-finite sensor samples without crashing', () {
      final engine = CrashDetectionEngine(profile: SensitivityProfile.bikeMoto);
      final t0 = DateTime(2026, 12, 14, 10, 20, 0);

      final invalidSamples = <SensorSample>[
        SensorSample(
          ax: double.nan,
          ay: 0,
          az: 9.8,
          gx: 0,
          gy: 0,
          gz: 0,
          timestamp: t0,
        ),
        SensorSample(
          ax: 0,
          ay: double.infinity,
          az: 9.8,
          gx: 0,
          gy: 0,
          gz: 0,
          timestamp: t0.add(const Duration(milliseconds: 50)),
        ),
        SensorSample(
          ax: 0,
          ay: 0,
          az: 9.8,
          gx: double.negativeInfinity,
          gy: 0,
          gz: 0,
          timestamp: t0.add(const Duration(milliseconds: 100)),
        ),
        SensorSample(
          ax: 0,
          ay: 0,
          az: 9.8,
          gx: 0,
          gy: 0,
          gz: 0,
          timestamp: t0.add(const Duration(milliseconds: 150)),
          speedMetersPerSecond: double.nan,
        ),
      ];

      for (final sample in invalidSamples) {
        expect(engine.processSample(sample), isNull);
      }
      expect(engine.phase, DetectionPhase.monitoring);

      // Incluso durante verificación post-impacto, un sample NaN se descarta limpiamente.
      engine.processSample(
        SensorSample(
          ax: 35.0,
          ay: 0,
          az: 0,
          gx: 4.5,
          gy: 2.0,
          gz: 1.0,
          timestamp: t0.add(const Duration(milliseconds: 200)),
        ),
      );
      expect(engine.phase, DetectionPhase.verifyingPostImpact);

      expect(
        engine.processSample(
          SensorSample(
            ax: double.nan,
            ay: double.infinity,
            az: 0,
            gx: double.nan,
            gy: 0,
            gz: 0,
            timestamp: t0.add(const Duration(milliseconds: 500)),
          ),
        ),
        isNull,
      );
      expect(engine.phase, DetectionPhase.verifyingPostImpact);
    });

    test(
      'desk tap false positive (3.4 G, low rotation, no free-fall or posture change) does not reach critical in personalFall',
      () {
        final engine = CrashDetectionEngine(
          profile: SensitivityProfile.personalFall,
        );
        final t0 = DateTime(2026, 12, 14, 10, 25, 0);

        final samples = <SensorSample>[
          // Teléfono apoyado plano sobre escritorio (~1.0 G, sin caída libre)
          for (int i = 0; i < 4; i++)
            SensorSample(
              ax: 0.0,
              ay: 0.0,
              az: 9.8,
              gx: 0.02,
              gy: 0.01,
              gz: 0.01,
              timestamp: t0.add(Duration(milliseconds: i * 200)),
            ),
          // Golpe seco sobre escritorio: 3.4 G, baja rotación
          SensorSample(
            ax: 0.5,
            ay: 0.5,
            az: 33.34,
            gx: 0.3,
            gy: 0.25,
            gz: 0.15,
            timestamp: t0.add(const Duration(milliseconds: 800)),
          ),
          // Sigue plano sobre el escritorio (misma orientación Δθ ≈ 0°)
          for (int i = 1; i <= 6; i++)
            SensorSample(
              ax: 0.05,
              ay: -0.05,
              az: 9.8,
              gx: 0.02,
              gy: 0.02,
              gz: 0.01,
              timestamp: t0.add(Duration(milliseconds: 1400 + i * 350)),
            ),
        ];

        final result = engine.evaluateSequence(samples);

        expect(result, isNotNull);
        expect(result!.severity, isNot(CrashSeverity.critical));
        expect(result.severityScore, lessThan(70));
        expect(result.triggersSosCountdown, isFalse);
        expect(result.scoreBreakdown, isNotNull);
        expect(result.scoreBreakdown!.freeFallDetected, isFalse);
        expect(result.scoreBreakdown!.orientationChangeDeg, lessThan(15.0));
        expect(result.scoreBreakdown!.totalScore, result.severityScore);
      },
    );

    test(
      'real personal fall with free-fall, posture change, rotation and stillness triggers critical',
      () {
        final engine = CrashDetectionEngine(
          profile: SensitivityProfile.personalFall,
        );
        final t0 = DateTime(2026, 12, 14, 10, 28, 0);

        final samples = <SensorSample>[
          // Persona caminando con teléfono vertical
          SensorSample(
            ax: 0.0,
            ay: 9.8,
            az: 0.2,
            gx: 0.2,
            gy: 0.1,
            gz: 0.1,
            timestamp: t0,
          ),
          // Caída libre previa (< 0.45 G)
          SensorSample(
            ax: 0.4,
            ay: 1.5,
            az: 0.5,
            gx: 1.5,
            gy: 1.2,
            gz: 0.8,
            timestamp: t0.add(const Duration(milliseconds: 250)),
          ),
          // Impacto contra el suelo (~3.4 G) con rotación elevada
          SensorSample(
            ax: 20.0,
            ay: 8.0,
            az: 25.5,
            gx: 2.8,
            gy: 2.2,
            gz: 1.4,
            timestamp: t0.add(const Duration(milliseconds: 450)),
          ),
          // Teléfono queda horizontal en el suelo (Δθ ≈ 90°) e inmóvil
          for (int i = 1; i <= 6; i++)
            SensorSample(
              ax: 0.2,
              ay: 0.2,
              az: 9.8,
              gx: 0.03,
              gy: 0.02,
              gz: 0.02,
              timestamp: t0.add(Duration(milliseconds: 1050 + i * 350)),
            ),
        ];

        final result = engine.evaluateSequence(samples);

        expect(result, isNotNull);
        expect(result!.severity, CrashSeverity.critical);
        expect(result.severityScore, greaterThanOrEqualTo(70));
        expect(result.triggersSosCountdown, isTrue);
        expect(result.scoreBreakdown, isNotNull);
        expect(result.scoreBreakdown!.freeFallDetected, isTrue);
        expect(result.scoreBreakdown!.orientationChangeDeg, greaterThan(70.0));
        expect(result.scoreBreakdown!.posturePoints, greaterThan(0.0));
        expect(result.scoreBreakdown!.totalScore, result.severityScore);
      },
    );

    test(
      'device without gyroscope (gyroscopeAvailable = false) detects critical car crash (4.6 G + stillness)',
      () {
        final engine = CrashDetectionEngine(
          profile: SensitivityProfile.car,
          gyroscopeAvailable: false,
        );
        expect(engine.gyroscopeAvailable, isFalse);

        final t0 = DateTime(2026, 12, 14, 10, 30, 0);
        final samples = <SensorSample>[
          // Impacto vehicular de 4.6 G sin lecturas de giroscopio (0 rad/s)
          SensorSample(
            ax: 45.11, // ~4.6 G
            ay: 0.0,
            az: 0.0,
            gx: 0.0,
            gy: 0.0,
            gz: 0.0,
            timestamp: t0,
          ),
          // Inmovilidad post-impacto
          for (int i = 1; i <= 6; i++)
            SensorSample(
              ax: 0.1,
              ay: 0.1,
              az: 9.8,
              gx: 0.0,
              gy: 0.0,
              gz: 0.0,
              timestamp: t0.add(Duration(milliseconds: 600 + i * 350)),
            ),
        ];

        final result = engine.evaluateSequence(samples);

        expect(result, isNotNull);
        expect(result!.severity, CrashSeverity.critical);
        expect(result.severityScore, greaterThanOrEqualTo(70));
        expect(result.postImpactStillness, isTrue);
        expect(result.triggersSosCountdown, isTrue);
        expect(result.scoreBreakdown, isNotNull);
        expect(result.scoreBreakdown!.gyroscopeUsed, isFalse);
        expect(result.scoreBreakdown!.rotationPoints, 0.0);
        expect(result.scoreBreakdown!.totalScore, result.severityScore);
      },
    );

    test(
      'reset clears last speed and cooldown timestamp, and simulations never block an immediate real impact',
      () {
        final engine = CrashDetectionEngine(
          profile: SensitivityProfile.bikeMoto,
        );
        final t0 = DateTime(2026, 12, 14, 10, 40, 0);

        List<SensorSample> buildCriticalSequence(
          DateTime start, {
          double? preSpeed,
          double? postSpeed,
        }) {
          return <SensorSample>[
            SensorSample(
              ax: 0,
              ay: 0,
              az: 9.8,
              gx: 0.1,
              gy: 0.0,
              gz: 0.0,
              timestamp: start,
              speedMetersPerSecond: preSpeed,
            ),
            SensorSample(
              ax: 38.0,
              ay: -25.0,
              az: 20.0,
              gx: 4.2,
              gy: 3.5,
              gz: -2.0,
              timestamp: start.add(const Duration(milliseconds: 100)),
              speedMetersPerSecond: 1.5,
            ),
            for (int i = 1; i <= 6; i++)
              SensorSample(
                ax: 0.3,
                ay: 9.7,
                az: 0.2,
                gx: 0.05,
                gy: 0.05,
                gz: 0.02,
                timestamp: start.add(Duration(milliseconds: 600 + i * 350)),
                speedMetersPerSecond: postSpeed,
              ),
          ];
        }

        // 1. Una simulación NO debe activar cooldown para un impacto real inmediato.
        final simResult = engine.evaluateSequence(
          buildCriticalSequence(t0, preSpeed: 10.0, postSpeed: 0.0),
          isSimulated: true,
        );
        expect(simResult, isNotNull);
        expect(simResult!.isSimulated, isTrue);

        // Solo 500 ms después del fin de la simulación (dentro de cooldownDuration=4s),
        // un impacto real SÍ debe iniciar verificación y completar evaluación.
        final realStart = t0.add(const Duration(milliseconds: 3200));
        CrashAssessment? realResult;
        for (final s in buildCriticalSequence(
          realStart,
          preSpeed: null,
          postSpeed: 0.0,
        )) {
          realResult ??= engine.processSample(s, isSimulated: false);
        }
        expect(realResult, isNotNull);
        expect(realResult!.isSimulated, isFalse);
        expect(realResult.severity, CrashSeverity.critical);
        // Además, la velocidad de la simulación previa (10 m/s) NO debe haberse fugado al real.
        expect(realResult.scoreBreakdown!.speedDropPoints, 0.0);

        // 2. Un impacto real SÍ activa cooldown inmediatamente después.
        final afterReal = realResult.timestamp.add(const Duration(seconds: 1));
        engine.processSample(
          SensorSample(
            ax: 40.0,
            ay: 0,
            az: 0,
            gx: 5.0,
            gy: 0,
            gz: 0,
            timestamp: afterReal,
          ),
        );
        expect(engine.phase, DetectionPhase.monitoring);

        // 3. reset() limpia tanto cooldown como última velocidad almacenada.
        engine.processSample(
          SensorSample(
            ax: 0,
            ay: 0,
            az: 9.8,
            gx: 0,
            gy: 0,
            gz: 0,
            timestamp: afterReal.add(const Duration(milliseconds: 100)),
            speedMetersPerSecond: 12.0,
          ),
        );
        engine.reset();

        // Tras reset(), un impacto dentro del cooldown previo SÍ se procesa,
        // y la velocidad de 12 m/s previa al reset NO debe producir speedDropPoints.
        final postResetStart = afterReal.add(const Duration(milliseconds: 200));
        CrashAssessment? postResetResult;
        for (final s in buildCriticalSequence(
          postResetStart,
          preSpeed: null,
          postSpeed: 0.0,
        )) {
          postResetResult ??= engine.processSample(s, isSimulated: false);
        }
        expect(postResetResult, isNotNull);
        expect(postResetResult!.scoreBreakdown, isNotNull);
        expect(postResetResult.scoreBreakdown!.speedDropPoints, 0.0);
        expect(
          postResetResult.scoreBreakdown!.totalScore,
          postResetResult.severityScore,
        );
      },
    );

    test(
      'expires stale GPS speed via TTL, requires minimum post-impact samples for stillness, and resets on clock regression',
      () {
        final engine = CrashDetectionEngine(
          profile: SensitivityProfile.car,
          speedSampleTtl: const Duration(seconds: 10),
          minPostImpactSamples: 3,
        );
        final t0 = DateTime(2026, 12, 14, 11, 0, 0);

        // Velocidad registrada hace 15 s (excede TTL de 10 s).
        engine.processSample(
          SensorSample(
            ax: 0,
            ay: 0,
            az: 9.8,
            gx: 0,
            gy: 0,
            gz: 0,
            timestamp: t0,
            speedMetersPerSecond: 15.0,
          ),
        );

        final tImpact = t0.add(const Duration(seconds: 15));
        engine.processSample(
          SensorSample(
            ax: 40.0,
            ay: 0,
            az: 0,
            gx: 3.0,
            gy: 2.0,
            gz: 1.0,
            timestamp: tImpact,
          ),
        );
        expect(engine.phase, DetectionPhase.verifyingPostImpact);

        // Solo 1 muestra post-impacto al final de la ventana (< minPostImpactSamples=3).
        final sparseAssessment = engine.processSample(
          SensorSample(
            ax: 0,
            ay: 0,
            az: 9.8,
            gx: 0,
            gy: 0,
            gz: 0,
            timestamp: tImpact.add(const Duration(milliseconds: 2600)),
            speedMetersPerSecond: 0.0,
          ),
        );
        expect(sparseAssessment, isNotNull);
        expect(sparseAssessment!.postImpactStillness, isFalse);
        expect(sparseAssessment.scoreBreakdown!.stillnessPoints, 0.0);
        expect(sparseAssessment.scoreBreakdown!.speedDropPoints, 0.0);
        expect(
          sparseAssessment.scoreBreakdown!.totalScore,
          sparseAssessment.severityScore,
        );

        // Retroceso de reloj durante verificación reinicia limpiamente a monitoring.
        engine.reset();
        final t2 = DateTime(2026, 12, 14, 11, 5, 0);
        engine.processSample(
          SensorSample(
            ax: 40.0,
            ay: 0,
            az: 0,
            gx: 2.0,
            gy: 1.0,
            gz: 0.5,
            timestamp: t2,
          ),
        );
        expect(engine.phase, DetectionPhase.verifyingPostImpact);
        expect(
          engine.processSample(
            SensorSample(
              ax: 0,
              ay: 0,
              az: 9.8,
              gx: 0,
              gy: 0,
              gz: 0,
              timestamp: t2.subtract(const Duration(seconds: 1)),
            ),
          ),
          isNull,
        );
        expect(engine.phase, DetectionPhase.monitoring);
      },
    );

    test(
      'scoreBreakdown is always present and consistent with severityScore across profiles',
      () {
        final t0 = DateTime(2026, 12, 14, 11, 10, 0);

        for (final profile in SensitivityProfile.values) {
          final engine = CrashDetectionEngine(profile: profile);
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

          final result = engine.evaluateSequence(samples, isSimulated: true);
          expect(result, isNotNull);
          expect(result!.severity, CrashSeverity.critical);
          expect(result.scoreBreakdown, isNotNull);
          expect(result.scoreBreakdown!.totalScore, result.severityScore);
          expect(result.scoreBreakdown!.gyroscopeUsed, isTrue);
          expect(result.scoreBreakdown!.speedDropPoints, greaterThan(0.0));
          expect(result.scoreBreakdown!.orientationChangeDeg, greaterThan(70.0));

          // Secuencia moderada equivalente a MonitorController.simulateModerateFall
          final moderateTarget =
              profile.gThreshold * 1.05 * SensorSample.standardGravity;
          final moderateResult = engine.evaluateSequence(
            <SensorSample>[
              SensorSample(
                ax: moderateTarget,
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
            ],
            isSimulated: true,
          );
          expect(moderateResult, isNotNull);
          expect(moderateResult!.severity, CrashSeverity.moderate);
          expect(moderateResult.isFalsePositiveFiltered, isFalse);
          expect(
            moderateResult.scoreBreakdown!.totalScore,
            moderateResult.severityScore,
          );

          // Secuencia falso positivo equivalente a MonitorController.simulatePocketFalsePositive
          final fpTarget =
              profile.gThreshold * 1.15 * SensorSample.standardGravity;
          final fpResult = engine.evaluateSequence(
            <SensorSample>[
              SensorSample(
                ax: fpTarget,
                ay: 4.0,
                az: 2.0,
                gx: 2.2,
                gy: 1.5,
                gz: 1.0,
                timestamp: t0,
              ),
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
            ],
            isSimulated: true,
          );
          expect(fpResult, isNotNull);
          expect(fpResult!.isFalsePositiveFiltered, isTrue);
          expect(fpResult.severity, CrashSeverity.low);
          expect(fpResult.scoreBreakdown!.totalScore, fpResult.severityScore);
        }
      },
    );
  });
}
