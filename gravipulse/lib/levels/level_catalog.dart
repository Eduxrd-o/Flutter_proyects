import 'dart:math' as math;

import '../models/game_models.dart';
import '../models/vec2.dart';

/// Catalogo de los 6 niveles de campana y generador procedural del Modo Infinito.
class LevelCatalog {
  static final List<LevelDefinition> campaignLevels = <LevelDefinition>[
    // NIVEL 1: Introduccion al acelerometro y calibracion
    const LevelDefinition(
      id: 1,
      name: 'Etapa 1: Playa de San Diego',
      subtitle: 'Salida de la carrera • Acelerometro',
      hint: 'Inclina el telefono para guiar la Steel Ball y recoger las 4 estrellas.',
      timeLimitSeconds: 50,
      spawn: Vec2(0.18, 1.24),
      exitPosition: Vec2(0.82, 0.16),
      walls: [
        WallRect(id: 'l1_w1', left: 0.0, top: 0.92, width: 0.66, height: 0.05),
        WallRect(id: 'l1_w2', left: 0.34, top: 0.46, width: 0.66, height: 0.05),
      ],
      cores: [
        EnergyCore(id: 'l1_c1', position: Vec2(0.52, 1.18)),
        EnergyCore(id: 'l1_c2', position: Vec2(0.84, 0.80)),
        EnergyCore(id: 'l1_c3', position: Vec2(0.18, 0.68)),
        EnergyCore(id: 'l1_c4', position: Vec2(0.50, 0.24)),
      ],
    ),

    // NIVEL 2: Barreras destructibles con Pulso EMP (giroscopio)
    const LevelDefinition(
      id: 2,
      name: 'Etapa 2: Desierto de Arizona',
      subtitle: 'Golden Spin • Giroscopio',
      hint:
          'Haz un giro rapido de muneca cerca de las barreras rosadas para romperlas con el Golden Spin.',
      timeLimitSeconds: 55,
      spawn: Vec2(0.50, 1.26),
      exitPosition: Vec2(0.50, 0.14),
      walls: [
        WallRect(id: 'l2_w1', left: 0.0, top: 0.86, width: 0.34, height: 0.05),
        WallRect(id: 'l2_w2', left: 0.66, top: 0.86, width: 0.34, height: 0.05),
        WallRect(
          id: 'l2_gate1',
          left: 0.34,
          top: 0.86,
          width: 0.32,
          height: 0.05,
          destructible: true,
        ),
        WallRect(id: 'l2_w3', left: 0.0, top: 0.42, width: 0.34, height: 0.05),
        WallRect(id: 'l2_w4', left: 0.66, top: 0.42, width: 0.34, height: 0.05),
        WallRect(
          id: 'l2_gate2',
          left: 0.34,
          top: 0.42,
          width: 0.32,
          height: 0.05,
          destructible: true,
        ),
      ],
      cores: [
        EnergyCore(id: 'l2_c1', position: Vec2(0.20, 1.08)),
        EnergyCore(id: 'l2_c2', position: Vec2(0.80, 1.08)),
        EnergyCore(id: 'l2_c3', position: Vec2(0.50, 0.64)),
        EnergyCore(id: 'l2_c4', position: Vec2(0.20, 0.24)),
        EnergyCore(id: 'l2_c5', position: Vec2(0.80, 0.24)),
      ],
    ),

    // NIVEL 3: Agujero negro, hielo resbaladizo y fango gravitacional
    const LevelDefinition(
      id: 3,
      name: 'Etapa 3: Montanas Rocosas',
      subtitle: 'Nieve, arena y vortice de gravedad',
      hint:
          'Evita el centro del vortice; si te atrae, libera el Golden Spin para escapar.',
      timeLimitSeconds: 60,
      spawn: Vec2(0.16, 1.24),
      exitPosition: Vec2(0.84, 0.16),
      walls: [
        WallRect(id: 'l3_w1', left: 0.0, top: 0.52, width: 0.24, height: 0.05),
        WallRect(
          id: 'l3_gate',
          left: 0.24,
          top: 0.52,
          width: 0.16,
          height: 0.05,
          destructible: true,
        ),
        WallRect(id: 'l3_w2', left: 0.76, top: 0.84, width: 0.24, height: 0.05),
      ],
      zones: [
        SurfaceZone(
          left: 0.08,
          top: 0.12,
          width: 0.56,
          height: 0.26,
          type: SurfaceType.ice,
        ),
        SurfaceZone(
          left: 0.46,
          top: 1.04,
          width: 0.46,
          height: 0.24,
          type: SurfaceType.mud,
        ),
      ],
      blackHoles: [
        BlackHole(
          id: 'l3_bh1',
          position: Vec2(0.50, 0.70),
          coreRadius: 0.044,
          pullRadius: 0.27,
          strength: 1.35,
        ),
      ],
      cores: [
        EnergyCore(id: 'l3_c1', position: Vec2(0.80, 1.16)),
        EnergyCore(id: 'l3_c2', position: Vec2(0.16, 0.78)),
        EnergyCore(id: 'l3_c3', position: Vec2(0.84, 0.56)),
        EnergyCore(id: 'l3_c4', position: Vec2(0.30, 0.24)),
        EnergyCore(id: 'l3_c5', position: Vec2(0.50, 0.40)),
      ],
    ),

    // NIVEL 4: Portales cuanticos y laseres temporizados
    const LevelDefinition(
      id: 4,
      name: 'Etapa 4: Dimension D4C',
      subtitle: 'Grietas dimensionales y trampas',
      hint:
          'Cruza las grietas dimensionales D4C para llegar al sector superior esquivando los laseres.',
      timeLimitSeconds: 65,
      spawn: Vec2(0.16, 1.24),
      exitPosition: Vec2(0.84, 0.16),
      walls: [
        WallRect(id: 'l4_mid', left: 0.0, top: 0.68, width: 1.0, height: 0.05),
        WallRect(id: 'l4_bot', left: 0.48, top: 0.96, width: 0.05, height: 0.44),
        WallRect(id: 'l4_top', left: 0.48, top: 0.0, width: 0.05, height: 0.44),
      ],
      portals: [
        PortalPair(
          id: 'l4_p1',
          entryA: Vec2(0.82, 1.20),
          entryB: Vec2(0.18, 0.20),
        ),
      ],
      lasers: [
        LaserBeam(
          id: 'l4_las1',
          start: Vec2(0.53, 0.84),
          end: Vec2(0.96, 0.84),
          periodSeconds: 3.4,
          dutyCycle: 0.42,
        ),
        LaserBeam(
          id: 'l4_las2',
          start: Vec2(0.04, 0.54),
          end: Vec2(0.48, 0.54),
          periodSeconds: 3.0,
          dutyCycle: 0.42,
          phaseOffset: 1.5,
        ),
      ],
      cores: [
        EnergyCore(id: 'l4_c1', position: Vec2(0.24, 0.92)),
        EnergyCore(id: 'l4_c2', position: Vec2(0.76, 1.02)),
        EnergyCore(id: 'l4_c3', position: Vec2(0.26, 0.42)),
        EnergyCore(id: 'l4_c4', position: Vec2(0.76, 0.48)),
        EnergyCore(id: 'l4_c5', position: Vec2(0.66, 0.20)),
      ],
    ),

    // NIVEL 5: Radar magnetico y cristales de fase ocultos
    const LevelDefinition(
      id: 5,
      name: 'Etapa 5: Ruta del Cadaver Santo',
      subtitle: 'Radar de Reliquias • Magnetometro',
      hint:
          'Orienta tu celular para barrer el haz dorado y revelar las Reliquias ocultas (x2).',
      timeLimitSeconds: 70,
      spawn: Vec2(0.50, 1.26),
      exitPosition: Vec2(0.50, 0.14),
      walls: [
        WallRect(id: 'l5_w1', left: 0.26, top: 0.94, width: 0.48, height: 0.05),
        WallRect(id: 'l5_w2', left: 0.0, top: 0.56, width: 0.34, height: 0.05),
        WallRect(id: 'l5_w3', left: 0.66, top: 0.56, width: 0.34, height: 0.05),
        WallRect(
          id: 'l5_gate',
          left: 0.34,
          top: 0.56,
          width: 0.32,
          height: 0.05,
          destructible: true,
        ),
      ],
      zones: [
        SurfaceZone(
          left: 0.18,
          top: 0.24,
          width: 0.64,
          height: 0.24,
          type: SurfaceType.ice,
        ),
      ],
      lasers: [
        LaserBeam(
          id: 'l5_las1',
          start: Vec2(0.05, 0.78),
          end: Vec2(0.42, 0.78),
          periodSeconds: 3.2,
          dutyCycle: 0.40,
        ),
      ],
      cores: [
        EnergyCore(id: 'l5_c1', position: Vec2(0.16, 1.12)),
        EnergyCore(id: 'l5_c2', position: Vec2(0.84, 1.12)),
        EnergyCore(id: 'l5_c3', position: Vec2(0.50, 0.36)),
        EnergyCore(
          id: 'l5_p1',
          position: Vec2(0.16, 0.34),
          isPhaseHidden: true,
          points: 140,
        ),
        EnergyCore(
          id: 'l5_p2',
          position: Vec2(0.84, 0.34),
          isPhaseHidden: true,
          points: 140,
        ),
        EnergyCore(
          id: 'l5_p3',
          position: Vec2(0.82, 0.76),
          isPhaseHidden: true,
          points: 140,
        ),
      ],
    ),

    // NIVEL 6: Desafio final con los 3 sensores y drones centinela
    const LevelDefinition(
      id: 6,
      name: 'Etapa 6: Meta en Manhattan',
      subtitle: 'Desafio final Steel Ball Run',
      hint:
          'Combina la Steel Ball, el Golden Spin contra Stands enemigos y el Radar del Cadaver Santo.',
      timeLimitSeconds: 80,
      spawn: Vec2(0.16, 1.26),
      exitPosition: Vec2(0.84, 0.14),
      walls: [
        WallRect(id: 'l6_w1', left: 0.0, top: 0.94, width: 0.52, height: 0.05),
        WallRect(
          id: 'l6_g1',
          left: 0.52,
          top: 0.94,
          width: 0.24,
          height: 0.05,
          destructible: true,
        ),
        WallRect(id: 'l6_w2', left: 0.36, top: 0.44, width: 0.64, height: 0.05),
        WallRect(
          id: 'l6_g2',
          left: 0.12,
          top: 0.44,
          width: 0.24,
          height: 0.05,
          destructible: true,
        ),
      ],
      blackHoles: [
        BlackHole(
          id: 'l6_bh1',
          position: Vec2(0.50, 0.70),
          coreRadius: 0.04,
          pullRadius: 0.22,
          strength: 1.25,
        ),
      ],
      portals: [
        PortalPair(
          id: 'l6_p1',
          entryA: Vec2(0.86, 1.22),
          entryB: Vec2(0.14, 0.20),
        ),
      ],
      lasers: [
        LaserBeam(
          id: 'l6_las1',
          start: Vec2(0.54, 0.24),
          end: Vec2(0.54, 0.44),
          periodSeconds: 2.8,
          dutyCycle: 0.42,
        ),
      ],
      drones: [
        PatrolDrone(
          id: 'l6_d1',
          waypoints: [Vec2(0.16, 0.78), Vec2(0.84, 0.78)],
          speed: 0.26,
        ),
        PatrolDrone(
          id: 'l6_d2',
          waypoints: [Vec2(0.20, 0.28), Vec2(0.72, 0.28)],
          speed: 0.30,
        ),
      ],
      cores: [
        EnergyCore(id: 'l6_c1', position: Vec2(0.50, 1.18)),
        EnergyCore(id: 'l6_c2', position: Vec2(0.84, 0.62)),
        EnergyCore(id: 'l6_c3', position: Vec2(0.18, 0.62)),
        EnergyCore(id: 'l6_c4', position: Vec2(0.42, 0.18)),
        EnergyCore(
          id: 'l6_ph1',
          position: Vec2(0.20, 1.08),
          isPhaseHidden: true,
          points: 160,
        ),
        EnergyCore(
          id: 'l6_ph2',
          position: Vec2(0.68, 0.20),
          isPhaseHidden: true,
          points: 160,
        ),
      ],
    ),
  ];

  /// Genera una oleada procedural con dificultad progresiva para el Modo Infinito.
  static LevelDefinition generateEndlessWave(int wave, {int? seed}) {
    final math.Random rng = math.Random(seed ?? (wave * 7919 + 42));
    final Vec2 spawn = const Vec2(0.18, 1.24);
    final Vec2 exit = const Vec2(0.82, 0.16);

    final List<WallRect> walls = <WallRect>[
      WallRect(
        id: 'e_${wave}_w1',
        left: rng.nextBool() ? 0.0 : 0.36,
        top: 0.90,
        width: 0.64,
        height: 0.045,
      ),
      WallRect(
        id: 'e_${wave}_w2',
        left: 0.24 + rng.nextDouble() * 0.22,
        top: 0.50,
        width: 0.36,
        height: 0.045,
        destructible: true,
      ),
    ];

    final List<SurfaceZone> zones = <SurfaceZone>[
      SurfaceZone(
        left: 0.12 + rng.nextDouble() * 0.32,
        top: 0.22 + rng.nextDouble() * 0.20,
        width: 0.44,
        height: 0.22,
        type: wave.isOdd ? SurfaceType.ice : SurfaceType.mud,
      ),
    ];

    final List<BlackHole> blackHoles = <BlackHole>[];
    if (wave >= 2) {
      blackHoles.add(
        BlackHole(
          id: 'e_${wave}_bh',
          position: Vec2(0.35 + rng.nextDouble() * 0.30, 0.70),
          coreRadius: 0.038,
          pullRadius: (0.20 + wave * 0.012).clamp(0.20, 0.28),
          strength: (1.05 + wave * 0.08).clamp(1.05, 1.65),
        ),
      );
    }

    final List<LaserBeam> lasers = <LaserBeam>[];
    if (wave >= 3) {
      final double laserY = 0.62 + rng.nextDouble() * 0.16;
      lasers.add(
        LaserBeam(
          id: 'e_${wave}_las',
          start: Vec2(0.06, laserY),
          end: Vec2(0.46, laserY),
          periodSeconds: (3.2 - wave * 0.1).clamp(2.1, 3.2),
          dutyCycle: 0.42,
        ),
      );
    }

    final List<PatrolDrone> drones = <PatrolDrone>[];
    if (wave >= 2) {
      final int droneCount = wave >= 5 ? 2 : 1;
      for (int i = 0; i < droneCount; i++) {
        final double y = i == 0 ? 0.34 : 1.06;
        drones.add(
          PatrolDrone(
            id: 'e_${wave}_d$i',
            waypoints: [Vec2(0.16, y), Vec2(0.84, y)],
            speed: (0.22 + wave * 0.025).clamp(0.22, 0.46),
          ),
        );
      }
    }

    final List<Vec2> occupied = <Vec2>[
      spawn,
      exit,
      ...blackHoles.map((b) => b.position),
    ];

    final int totalCores = (4 + (wave ~/ 2)).clamp(4, 7);
    final List<EnergyCore> cores = <EnergyCore>[];
    for (int i = 0; i < totalCores; i++) {
      final Vec2 pos = _findSafePoint(rng, walls, occupied);
      occupied.add(pos);
      final bool hidden = wave >= 3 && i == totalCores - 1;
      cores.add(
        EnergyCore(
          id: 'e_${wave}_c$i',
          position: pos,
          isPhaseHidden: hidden,
          points: hidden ? 160 : 110,
        ),
      );
    }

    return LevelDefinition(
      id: 100 + wave,
      name: 'Rotacion Infinita #$wave',
      subtitle: 'Infinite Spin • Supervivencia',
      hint: 'Domina la Rotacion Infinita y supera tramos cada vez mas intensos.',
      timeLimitSeconds: (48 - wave * 1.5).clamp(28.0, 48.0),
      spawn: spawn,
      exitPosition: exit,
      walls: walls,
      zones: zones,
      blackHoles: blackHoles,
      lasers: lasers,
      drones: drones,
      cores: cores,
      isEndless: true,
    );
  }

  static Vec2 _findSafePoint(
    math.Random rng,
    List<WallRect> walls,
    List<Vec2> occupied,
  ) {
    for (int attempt = 0; attempt < 60; attempt++) {
      final Vec2 candidate = Vec2(
        0.12 + rng.nextDouble() * 0.76,
        0.16 + rng.nextDouble() * 1.06,
      );

      bool collidesWall = false;
      for (final WallRect w in walls) {
        if (candidate.x >= w.left - 0.07 &&
            candidate.x <= w.right + 0.07 &&
            candidate.y >= w.top - 0.07 &&
            candidate.y <= w.bottom + 0.07) {
          collidesWall = true;
          break;
        }
      }
      if (collidesWall) continue;

      bool tooClose = false;
      for (final Vec2 other in occupied) {
        if (candidate.distanceTo(other) < 0.16) {
          tooClose = true;
          break;
        }
      }
      if (!tooClose) return candidate;
    }
    return const Vec2(0.50, 0.72);
  }
}
