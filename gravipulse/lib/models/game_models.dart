import 'vec2.dart';

/// Dimensiones logicas de la arena (relacion 5:7 vertical, independiente de pantalla).
class ArenaBounds {
  static const double width = 1.0;
  static const double height = 1.4;
  static const double aspectRatio = width / height;
}

enum GameStatus { ready, playing, paused, won, lost }

enum SurfaceType { ice, mud }

class WallRect {
  const WallRect({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.destructible = false,
  });

  final String id;
  final double left;
  final double top;
  final double width;
  final double height;

  /// Si es true, es una barrera de cristal que se rompe con el Pulso EMP.
  final bool destructible;

  double get right => left + width;
  double get bottom => top + height;
  Vec2 get center => Vec2(left + width / 2, top + height / 2);
}

class SurfaceZone {
  const SurfaceZone({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.type,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final SurfaceType type;

  bool contains(Vec2 point) {
    return point.x >= left &&
        point.x <= left + width &&
        point.y >= top &&
        point.y <= top + height;
  }
}

class EnergyCore {
  const EnergyCore({
    required this.id,
    required this.position,
    this.radius = 0.032,
    this.isPhaseHidden = false,
    this.points = 100,
  });

  final String id;
  final Vec2 position;
  final double radius;

  /// Si es true, solo se materializa cuando el haz del magnetometro lo ilumina.
  final bool isPhaseHidden;
  final int points;
}

class BlackHole {
  const BlackHole({
    required this.id,
    required this.position,
    this.coreRadius = 0.042,
    this.pullRadius = 0.24,
    this.strength = 1.35,
  });

  final String id;
  final Vec2 position;
  final double coreRadius;
  final double pullRadius;
  final double strength;
}

class PortalPair {
  const PortalPair({
    required this.id,
    required this.entryA,
    required this.entryB,
    this.radius = 0.048,
    this.colorValue = 0xFF9B5DE5,
  });

  final String id;
  final Vec2 entryA;
  final Vec2 entryB;
  final double radius;
  final int colorValue;
}

class LaserBeam {
  const LaserBeam({
    required this.id,
    required this.start,
    required this.end,
    this.periodSeconds = 3.2,
    this.dutyCycle = 0.45,
    this.phaseOffset = 0.0,
  });

  final String id;
  final Vec2 start;
  final Vec2 end;
  final double periodSeconds;
  final double dutyCycle;
  final double phaseOffset;

  bool isActiveAt(double elapsedSeconds) {
    final double cycle =
        ((elapsedSeconds + phaseOffset) % periodSeconds) / periodSeconds;
    return cycle < dutyCycle;
  }
}

class PatrolDrone {
  const PatrolDrone({
    required this.id,
    required this.waypoints,
    this.speed = 0.26,
    this.radius = 0.036,
  });

  final String id;
  final List<Vec2> waypoints;
  final double speed;
  final double radius;
}

class LevelDefinition {
  const LevelDefinition({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.hint,
    required this.timeLimitSeconds,
    required this.spawn,
    required this.exitPosition,
    this.exitRadius = 0.056,
    this.walls = const [],
    this.zones = const [],
    this.cores = const [],
    this.blackHoles = const [],
    this.portals = const [],
    this.lasers = const [],
    this.drones = const [],
    this.isEndless = false,
  });

  final int id;
  final String name;
  final String subtitle;
  final String hint;
  final double timeLimitSeconds;
  final Vec2 spawn;
  final Vec2 exitPosition;
  final double exitRadius;
  final List<WallRect> walls;
  final List<SurfaceZone> zones;
  final List<EnergyCore> cores;
  final List<BlackHole> blackHoles;
  final List<PortalPair> portals;
  final List<LaserBeam> lasers;
  final List<PatrolDrone> drones;
  final bool isEndless;
}

class PlayerBall {
  PlayerBall({
    required this.position,
    this.velocity = Vec2.zero,
    this.radius = 0.034,
  });

  Vec2 position;
  Vec2 velocity;
  final double radius;
  final List<Vec2> trail = <Vec2>[];

  void recordTrail({int maxLength = 16}) {
    trail.add(position);
    if (trail.length > maxLength) {
      trail.removeAt(0);
    }
  }
}
