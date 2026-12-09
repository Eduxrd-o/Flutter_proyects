import 'game_models.dart';
import 'vec2.dart';

/// Eventos discretos emitidos por el controlador para feedback haptico o sonido.
enum GameEvent {
  wallBounce,
  coreCollected,
  phaseCoreCollected,
  empFired,
  wallDestroyed,
  droneStunned,
  portalWarp,
  damageTaken,
  exitUnlocked,
  levelWon,
  levelLost,
  endlessWaveCleared,
}

/// Estado mutable en tiempo de ejecucion de un dron patrullero.
class RuntimeDrone {
  RuntimeDrone({required this.definition})
      : position = definition.waypoints.isNotEmpty
            ? definition.waypoints.first
            : Vec2.zero,
        _targetIndex = definition.waypoints.length > 1 ? 1 : 0;

  final PatrolDrone definition;
  Vec2 position;
  int _targetIndex;
  bool _reversing = false;

  /// Tiempo restante (en segundos) de aturdimiento por Pulso EMP.
  double stunRemaining = 0;

  bool get isStunned => stunRemaining > 0;

  void update(double dt) {
    if (stunRemaining > 0) {
      stunRemaining = (stunRemaining - dt).clamp(0.0, 10.0);
      return;
    }

    final List<Vec2> pts = definition.waypoints;
    if (pts.length < 2) return;

    final Vec2 target = pts[_targetIndex];
    final Vec2 toTarget = target - position;
    final double dist = toTarget.length;
    final double step = definition.speed * dt;

    if (dist <= step || dist < 1e-5) {
      position = target;
      if (!_reversing) {
        if (_targetIndex + 1 < pts.length) {
          _targetIndex++;
        } else {
          _reversing = true;
          _targetIndex = pts.length - 2;
        }
      } else {
        if (_targetIndex - 1 >= 0) {
          _targetIndex--;
        } else {
          _reversing = false;
          _targetIndex = 1;
        }
      }
    } else {
      position = position + toTarget.normalized * step;
    }
  }
}

/// Particula visual liviana para explosiones, chispas y recolecciones.
class GameParticle {
  GameParticle({
    required this.position,
    required this.velocity,
    required this.maxLife,
    required this.radius,
    required this.colorValue,
  }) : life = maxLife;

  Vec2 position;
  Vec2 velocity;
  double life;
  final double maxLife;
  final double radius;
  final int colorValue;

  double get progress => (life / maxLife).clamp(0.0, 1.0);

  void update(double dt) {
    position = position + velocity * dt;
    velocity = velocity * 0.94;
    life -= dt;
  }
}

/// Onda expansiva generada al disparar el Pulso EMP con el giroscopio.
class EmpWave {
  EmpWave({
    required this.origin,
    this.maxRadius = 0.36,
    this.maxLife = 0.48,
  }) : life = maxLife;

  final Vec2 origin;
  final double maxRadius;
  final double maxLife;
  double life;

  double get progress => 1.0 - (life / maxLife).clamp(0.0, 1.0);
  double get currentRadius => maxRadius * progress;

  void update(double dt) {
    life -= dt;
  }
}
