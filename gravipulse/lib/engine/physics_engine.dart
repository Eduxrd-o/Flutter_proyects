import 'dart:math' as math;

import '../models/game_models.dart';
import '../models/vec2.dart';

/// Resultado de un paso de simulacion fisica.
class PhysicsStepResult {
  const PhysicsStepResult({
    this.maxImpactSpeed = 0,
    this.suckedByBlackHole = false,
    this.activeSurface,
  });

  /// Velocidad de impacto contra muros o bordes (para feedback haptico y chispas).
  final double maxImpactSpeed;

  /// True si la esfera entro al horizonte de eventos de un agujero negro.
  final bool suckedByBlackHole;

  /// Superficie especial bajo la esfera (hielo o fango), si existe.
  final SurfaceType? activeSurface;
}

/// Motor de fisica 2D determinista con sub-stepping para evitar atravesar muros.
class PhysicsEngine {
  static const double baseAcceleration = 2.05;
  static const double maxSpeedNormal = 1.25;
  static const double maxSpeedMud = 0.58;
  static const double wallRestitution = 0.45;
  static const double _maxSubStep = 1.0 / 120.0;

  PhysicsStepResult step({
    required PlayerBall ball,
    required Vec2 tiltInput,
    required double dt,
    required List<WallRect> activeWalls,
    required List<SurfaceZone> zones,
    required List<BlackHole> blackHoles,
  }) {
    if (dt <= 0) return const PhysicsStepResult();

    // Limitamos dt grande (por ejemplo al volver de pausa) y dividimos en subpasos.
    final double clampedDt = dt.clamp(0.0, 0.05);
    final int subSteps = (clampedDt / _maxSubStep).ceil().clamp(1, 8);
    final double subDt = clampedDt / subSteps;

    double maxImpact = 0;
    bool sucked = false;
    SurfaceType? activeSurface;

    for (int i = 0; i < subSteps; i++) {
      activeSurface = _detectSurface(ball.position, zones);

      // 1. Aceleracion desde el acelerometro (menor agarre en hielo, menor empuje en fango).
      final double accelFactor = switch (activeSurface) {
        SurfaceType.ice => 0.72,
        SurfaceType.mud => 0.55,
        null => 1.0,
      };
      Vec2 acceleration = tiltInput * (baseAcceleration * accelFactor);

      // 2. Atraccion radial de agujeros negros.
      for (final BlackHole hole in blackHoles) {
        final Vec2 toHole = hole.position - ball.position;
        final double dist = toHole.length;

        if (dist < hole.coreRadius + ball.radius * 0.45) {
          sucked = true;
        } else if (dist < hole.pullRadius && dist > 1e-5) {
          final double falloff = 1.0 - (dist / hole.pullRadius);
          final double pullMag = hole.strength * (0.35 + falloff * falloff * 2.2);
          acceleration = acceleration + toHole.normalized * pullMag;
        }
      }

      // 3. Integracion de velocidad y friccion independiente del framerate.
      Vec2 nextVel = ball.velocity + acceleration * subDt;
      final double dampingPer60Hz = switch (activeSurface) {
        SurfaceType.ice => 0.994,
        SurfaceType.mud => 0.87,
        null => 0.965,
      };
      final double damping = math.pow(dampingPer60Hz, subDt * 60.0).toDouble();
      nextVel = nextVel * damping;

      final double maxSpeed =
          activeSurface == SurfaceType.mud ? maxSpeedMud : maxSpeedNormal;
      nextVel = nextVel.clampMagnitude(maxSpeed);

      ball.velocity = nextVel;
      ball.position = ball.position + ball.velocity * subDt;

      // 4. Colisiones con los bordes de la arena.
      final double borderImpact = _resolveBoundaryCollisions(ball);
      if (borderImpact > maxImpact) maxImpact = borderImpact;

      // 5. Colisiones circulo vs rectangulo contra muros activos.
      for (final WallRect wall in activeWalls) {
        final double impact = _resolveWallCollision(ball, wall);
        if (impact > maxImpact) maxImpact = impact;
      }
    }

    return PhysicsStepResult(
      maxImpactSpeed: maxImpact,
      suckedByBlackHole: sucked,
      activeSurface: activeSurface,
    );
  }

  SurfaceType? _detectSurface(Vec2 point, List<SurfaceZone> zones) {
    for (final SurfaceZone zone in zones) {
      if (zone.contains(point)) return zone.type;
    }
    return null;
  }

  double _resolveBoundaryCollisions(PlayerBall ball) {
    double impact = 0;
    double x = ball.position.x;
    double y = ball.position.y;
    double vx = ball.velocity.x;
    double vy = ball.velocity.y;
    final double r = ball.radius;

    if (x - r < 0) {
      x = r;
      impact = math.max(impact, vx.abs());
      vx = vx.abs() * wallRestitution;
    } else if (x + r > ArenaBounds.width) {
      x = ArenaBounds.width - r;
      impact = math.max(impact, vx.abs());
      vx = -vx.abs() * wallRestitution;
    }

    if (y - r < 0) {
      y = r;
      impact = math.max(impact, vy.abs());
      vy = vy.abs() * wallRestitution;
    } else if (y + r > ArenaBounds.height) {
      y = ArenaBounds.height - r;
      impact = math.max(impact, vy.abs());
      vy = -vy.abs() * wallRestitution;
    }

    ball.position = Vec2(x, y);
    ball.velocity = Vec2(vx, vy);
    return impact;
  }

  double _resolveWallCollision(PlayerBall ball, WallRect wall) {
    final double closestX = ball.position.x.clamp(wall.left, wall.right);
    final double closestY = ball.position.y.clamp(wall.top, wall.bottom);

    final double dx = ball.position.x - closestX;
    final double dy = ball.position.y - closestY;
    final double distSq = dx * dx + dy * dy;

    if (distSq >= ball.radius * ball.radius) return 0;

    Vec2 normal;
    double overlap;

    if (distSq > 1e-10) {
      final double dist = math.sqrt(distSq);
      normal = Vec2(dx / dist, dy / dist);
      overlap = ball.radius - dist;
    } else {
      // Caso extremo: el centro de la esfera quedo dentro del rectangulo.
      final double toLeft = (ball.position.x - wall.left).abs();
      final double toRight = (wall.right - ball.position.x).abs();
      final double toTop = (ball.position.y - wall.top).abs();
      final double toBottom = (wall.bottom - ball.position.y).abs();
      final double minEdge = math.min(
        math.min(toLeft, toRight),
        math.min(toTop, toBottom),
      );

      if (minEdge == toLeft) {
        normal = const Vec2(-1, 0);
        overlap = toLeft + ball.radius;
      } else if (minEdge == toRight) {
        normal = const Vec2(1, 0);
        overlap = toRight + ball.radius;
      } else if (minEdge == toTop) {
        normal = const Vec2(0, -1);
        overlap = toTop + ball.radius;
      } else {
        normal = const Vec2(0, 1);
        overlap = toBottom + ball.radius;
      }
    }

    ball.position = ball.position + normal * overlap;

    final double velAlongNormal = ball.velocity.dot(normal);
    if (velAlongNormal < 0) {
      ball.velocity =
          ball.velocity - normal * ((1.0 + wallRestitution) * velAlongNormal);
      return -velAlongNormal;
    }
    return 0;
  }

  /// Distancia minima entre un punto y un segmento (para colision con laseres).
  static double distancePointToSegment(Vec2 point, Vec2 a, Vec2 b) {
    final Vec2 ab = b - a;
    final double lenSq = ab.lengthSquared;
    if (lenSq < 1e-10) return point.distanceTo(a);
    final double t = ((point - a).dot(ab) / lenSq).clamp(0.0, 1.0);
    final Vec2 projection = a + ab * t;
    return point.distanceTo(projection);
  }
}
