import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/game_models.dart';
import '../models/runtime_entities.dart';
import '../models/sensor_snapshot.dart';
import '../models/vec2.dart';
import '../services/sensor_service.dart';
import 'physics_engine.dart';

/// Controlador principal de reglas, sensores en juego, obstaculos y puntuacion.
class GameController extends ChangeNotifier {
  GameController({
    PhysicsEngine? physicsEngine,
    this.onEvent,
  }) : _physics = physicsEngine ?? PhysicsEngine();

  static const int maxLives = 3;
  static const double empRadius = 0.35;
  static const double empChargeSeconds = 3.2;
  static const double radarHalfConeRad = 42.0 * math.pi / 180.0;
  static const double radarRange = 0.58;

  final PhysicsEngine _physics;
  final void Function(GameEvent event)? onEvent;
  final math.Random _random = math.Random();

  LevelDefinition? _level;
  LevelDefinition get level => _level!;
  bool get hasLevel => _level != null;

  GameStatus _status = GameStatus.ready;
  GameStatus get status => _status;

  PlayerBall _ball = PlayerBall(position: const Vec2(0.5, 0.7));
  PlayerBall get ball => _ball;

  int _lives = maxLives;
  int get lives => _lives;

  int _score = 0;
  int get score => _score;

  int _comboCount = 0;
  int get comboCount => _comboCount;
  double _comboTimer = 0;

  double _timeRemaining = 0;
  double get timeRemaining => _timeRemaining;

  double _elapsedSeconds = 0;
  double get elapsedSeconds => _elapsedSeconds;

  /// Energia del Pulso EMP en rango [0.0, 1.0]. Listo al llegar a 1.0.
  double _empEnergy = 1.0;
  double get empEnergy => _empEnergy;
  bool get isEmpReady => _empEnergy >= 0.99;

  /// Angulo actual del haz de radar en coordenadas de pantalla (-pi/2 = arriba).
  double _radarAngleRad = -math.pi / 2;
  double get radarAngleRad => _radarAngleRad;

  bool _magneticBonusActive = false;
  bool get magneticBonusActive => _magneticBonusActive;

  double _invulnerableTimer = 0;
  bool get isInvulnerable => _invulnerableTimer > 0;

  double _portalCooldown = 0;
  double _trailSampleTimer = 0;
  double _fallbackSweepAngle = -math.pi / 2;

  SurfaceType? _activeSurface;
  SurfaceType? get activeSurface => _activeSurface;

  String? _bannerMessage;
  String? get bannerMessage => _bannerMessage;
  double _bannerTimer = 0;

  int _endlessWave = 1;
  int get endlessWave => _endlessWave;

  int _starsEarned = 0;
  int get starsEarned => _starsEarned;

  final Set<String> _destroyedWallIds = <String>{};
  final Set<String> _collectedCoreIds = <String>{};
  final Set<String> _revealedCoreIds = <String>{};
  final List<RuntimeDrone> _drones = <RuntimeDrone>[];
  final List<GameParticle> _particles = <GameParticle>[];
  final List<EmpWave> _empWaves = <EmpWave>[];

  List<WallRect> get activeWalls => _level == null
      ? const []
      : _level!.walls
          .where((w) => !_destroyedWallIds.contains(w.id))
          .toList(growable: false);

  Set<String> get collectedCoreIds => Set.unmodifiable(_collectedCoreIds);
  Set<String> get revealedCoreIds => Set.unmodifiable(_revealedCoreIds);
  List<RuntimeDrone> get drones => List.unmodifiable(_drones);
  List<GameParticle> get particles => List.unmodifiable(_particles);
  List<EmpWave> get empWaves => List.unmodifiable(_empWaves);

  int get totalCores => _level?.cores.length ?? 0;
  int get collectedCoresCount => _collectedCoreIds.length;
  bool get exitUnlocked =>
      _level != null && _collectedCoreIds.length >= _level!.cores.length;

  void loadLevel(
    LevelDefinition definition, {
    bool preserveEndlessProgress = false,
  }) {
    _level = definition;
    _ball = PlayerBall(position: definition.spawn);
    _destroyedWallIds.clear();
    _collectedCoreIds.clear();
    _revealedCoreIds.clear();
    _particles.clear();
    _empWaves.clear();
    _drones
      ..clear()
      ..addAll(definition.drones.map((d) => RuntimeDrone(definition: d)));

    _timeRemaining = definition.timeLimitSeconds;
    _elapsedSeconds = 0;
    _invulnerableTimer = 0;
    _portalCooldown = 0;
    _trailSampleTimer = 0;
    _empEnergy = 1.0;
    _activeSurface = null;
    _starsEarned = 0;

    if (!preserveEndlessProgress) {
      _lives = maxLives;
      _score = 0;
      _comboCount = 0;
      _comboTimer = 0;
      _endlessWave = 1;
      _status = GameStatus.playing;
    } else {
      _endlessWave++;
      _status = GameStatus.playing;
    }

    _showBanner(definition.name, duration: 1.6);
    notifyListeners();
  }

  void togglePause() {
    if (_status == GameStatus.playing) {
      _status = GameStatus.paused;
      notifyListeners();
    } else if (_status == GameStatus.paused) {
      _status = GameStatus.playing;
      notifyListeners();
    }
  }

  void restart() {
    if (_level == null) return;
    loadLevel(_level!);
  }

  /// Ejecuta el Pulso Cuantico EMP (disparado por giroscopio o boton auxiliar).
  bool triggerEmpPulse() {
    if (_status != GameStatus.playing || _level == null || !isEmpReady) {
      return false;
    }

    _empEnergy = 0;
    _empWaves.add(EmpWave(origin: _ball.position, maxRadius: empRadius));
    _spawnBurst(_ball.position, colorValue: 0xFFFFD166, count: 24, speed: 0.78);
    _emit(GameEvent.empFired);

    bool hitSomething = false;

    // 1. Destruir barreras de cristal dentro del radio EMP.
    for (final WallRect wall in activeWalls) {
      if (!wall.destructible) continue;
      final double closestX = _ball.position.x.clamp(wall.left, wall.right);
      final double closestY = _ball.position.y.clamp(wall.top, wall.bottom);
      final double dist = _ball.position.distanceTo(Vec2(closestX, closestY));
      if (dist <= empRadius) {
        _destroyedWallIds.add(wall.id);
        _score += 75;
        hitSomething = true;
        _spawnBurst(wall.center, colorValue: 0xFFFF2E93, count: 16, speed: 0.6);
        _emit(GameEvent.wallDestroyed);
      }
    }

    // 2. Aturdir drones patrulleros cercanos durante 3.5 segundos.
    for (final RuntimeDrone drone in _drones) {
      if (_ball.position.distanceTo(drone.position) <= empRadius + 0.04) {
        drone.stunRemaining = 3.5;
        _score += 60;
        hitSomething = true;
        _spawnBurst(
          drone.position,
          colorValue: 0xFFFFD166,
          count: 14,
          speed: 0.55,
        );
        _emit(GameEvent.droneStunned);
      }
    }

    // 3. Impulso de escape si la esfera esta atrapada por un agujero negro.
    for (final BlackHole hole in _level!.blackHoles) {
      final Vec2 away = _ball.position - hole.position;
      if (away.length <= hole.pullRadius + 0.06 && away.length > 1e-4) {
        _ball.velocity = _ball.velocity + away.normalized * 0.85;
        hitSomething = true;
      }
    }

    _showBanner(
      hitSomething ? 'NYO-HO! GOLDEN SPIN' : 'GOLDEN SPIN ACTIVO',
      duration: 1.0,
    );
    notifyListeners();
    return true;
  }

  /// Actualiza fisica, sensores, obstaculos y reglas en cada frame.
  void update(double dt, SensorSnapshot sensor) {
    if (_status != GameStatus.playing || _level == null) return;

    final double safeDt = dt.clamp(0.0, 0.05);
    _elapsedSeconds += safeDt;
    _timeRemaining = (_timeRemaining - safeDt).clamp(0.0, 9999.0);

    if (_invulnerableTimer > 0) {
      _invulnerableTimer = (_invulnerableTimer - safeDt).clamp(0.0, 10.0);
    }
    if (_portalCooldown > 0) {
      _portalCooldown = (_portalCooldown - safeDt).clamp(0.0, 10.0);
    }
    if (_comboTimer > 0) {
      _comboTimer -= safeDt;
      if (_comboTimer <= 0) {
        _comboCount = 0;
      }
    }
    if (_bannerTimer > 0) {
      _bannerTimer -= safeDt;
      if (_bannerTimer <= 0) {
        _bannerMessage = null;
      }
    }

    // Recarga progresiva del Pulso EMP.
    if (_empEnergy < 1.0) {
      _empEnergy = (_empEnergy + safeDt / empChargeSeconds).clamp(0.0, 1.0);
    }

    // 1. Paso de fisica 2D con acelerometro.
    final PhysicsStepResult physicsResult = _physics.step(
      ball: _ball,
      tiltInput: Vec2(sensor.tiltX, sensor.tiltY),
      dt: safeDt,
      activeWalls: activeWalls,
      zones: _level!.zones,
      blackHoles: _level!.blackHoles,
    );
    _activeSurface = physicsResult.activeSurface;

    if (physicsResult.maxImpactSpeed > 0.32) {
      _spawnBurst(
        _ball.position,
        colorValue: 0xFF22E584,
        count: 6,
        speed: 0.35,
      );
      _emit(GameEvent.wallBounce);
    }

    if (physicsResult.suckedByBlackHole) {
      _applyDamage(resetToSpawn: true, reason: 'VORTICE DE GRAVEDAD');
    }

    // Estela luminosa de la esfera.
    _trailSampleTimer += safeDt;
    if (_trailSampleTimer >= 0.018) {
      _trailSampleTimer = 0;
      _ball.recordTrail();
    }

    // 2. Radar magnetico (magnetometro) -> revela cristales ocultos y bonus.
    _updateMagneticRadar(safeDt, sensor);

    // 3. Recoleccion de nucleos y cristales de fase.
    _checkCorePickups();

    // 4. Portales de teletransporte.
    _checkPortals();

    // 5. Laseres temporizados.
    _checkLasers();

    // 6. Drones patrulleros.
    _updateAndCheckDrones(safeDt);

    // 7. Particulas y ondas EMP.
    _updateEffects(safeDt);

    // 8. Condiciones de victoria y derrota.
    _checkWinOrLose();

    notifyListeners();
  }

  void _updateMagneticRadar(double dt, SensorSnapshot sensor) {
    if (sensor.hasMagnetometer) {
      // Cuando el magnetometro esta en 0 rad (calibrado), el haz apunta arriba (-pi/2).
      _radarAngleRad = sensor.magneticAngleRad - math.pi / 2;
    } else {
      // Barrido automatico suave como respaldo si se prueba en emulador sin magnetometro.
      _fallbackSweepAngle =
          SensorService.normalizeAngle(_fallbackSweepAngle + dt * 1.15);
      _radarAngleRad = _fallbackSweepAngle;
    }

    _revealedCoreIds.clear();
    bool bonus = false;

    for (final EnergyCore core in _level!.cores) {
      if (_collectedCoreIds.contains(core.id)) continue;
      if (_isInsideRadarCone(core.position)) {
        if (core.isPhaseHidden) {
          _revealedCoreIds.add(core.id);
          bonus = true;
        } else {
          bonus = true;
        }
      }
    }
    _magneticBonusActive = bonus;
  }

  bool _isInsideRadarCone(Vec2 target) {
    final Vec2 delta = target - _ball.position;
    final double dist = delta.length;
    if (dist < 0.05) return true;
    if (dist > radarRange) return false;
    final double targetAngle = math.atan2(delta.y, delta.x);
    final double diff =
        SensorService.normalizeAngle(targetAngle - _radarAngleRad).abs();
    return diff <= radarHalfConeRad;
  }

  void _checkCorePickups() {
    final bool wasUnlocked = exitUnlocked;

    for (final EnergyCore core in _level!.cores) {
      if (_collectedCoreIds.contains(core.id)) continue;

      // Los cristales de fase solo se pueden recoger si el radar los materializa.
      if (core.isPhaseHidden && !_revealedCoreIds.contains(core.id)) {
        continue;
      }

      final double hitDist = _ball.radius + core.radius;
      if (_ball.position.distanceTo(core.position) <= hitDist) {
        _collectedCoreIds.add(core.id);
        _comboCount++;
        _comboTimer = 4.5;
        _empEnergy = (_empEnergy + 0.25).clamp(0.0, 1.0);

        final bool aligned = _isInsideRadarCone(core.position);
        final double magMultiplier = core.isPhaseHidden
            ? 2.0
            : (aligned ? 1.5 : 1.0);
        final int comboBonus = (_comboCount - 1) * 25;
        final int gained = (core.points * magMultiplier).round() + comboBonus;
        _score += gained;

        _spawnBurst(
          core.position,
          colorValue: core.isPhaseHidden ? 0xFFFFD166 : 0xFF00E676,
          count: 16,
          speed: 0.6,
        );

        if (core.isPhaseHidden) {
          _showBanner('RELIQUIA SANTO +$gained (x2)', duration: 1.1);
          _emit(GameEvent.phaseCoreCollected);
        } else if (aligned) {
          _showBanner('SPIN MAGNETICO +$gained', duration: 0.9);
          _emit(GameEvent.coreCollected);
        } else {
          _emit(GameEvent.coreCollected);
        }
      }
    }

    if (!wasUnlocked && exitUnlocked) {
      _showBanner('META DE ETAPA ABIERTA', duration: 1.5);
      _emit(GameEvent.exitUnlocked);
    }
  }

  void _checkPortals() {
    if (_portalCooldown > 0) return;

    for (final PortalPair portal in _level!.portals) {
      if (_ball.position.distanceTo(portal.entryA) <= portal.radius) {
        _warpBall(portal.entryA, portal.entryB, portal.colorValue);
        return;
      }
      if (_ball.position.distanceTo(portal.entryB) <= portal.radius) {
        _warpBall(portal.entryB, portal.entryA, portal.colorValue);
        return;
      }
    }
  }

  void _warpBall(Vec2 from, Vec2 to, int colorValue) {
    _spawnBurst(from, colorValue: colorValue, count: 14, speed: 0.5);
    _ball.position = to;
    _ball.trail.clear();
    _spawnBurst(to, colorValue: colorValue, count: 14, speed: 0.5);
    _portalCooldown = 0.65;
    _showBanner('SALTO DIMENSIONAL D4C', duration: 0.8);
    _emit(GameEvent.portalWarp);
  }

  void _checkLasers() {
    if (isInvulnerable) return;

    for (final LaserBeam laser in _level!.lasers) {
      if (!laser.isActiveAt(_elapsedSeconds)) continue;
      final double dist = PhysicsEngine.distancePointToSegment(
        _ball.position,
        laser.start,
        laser.end,
      );
      if (dist <= _ball.radius + 0.012) {
        _applyDamage(resetToSpawn: false, reason: 'TRAMPA LASER');
        return;
      }
    }
  }

  void _updateAndCheckDrones(double dt) {
    for (final RuntimeDrone drone in _drones) {
      drone.update(dt);
      if (drone.isStunned || isInvulnerable) continue;

      final double dist = _ball.position.distanceTo(drone.position);
      if (dist <= _ball.radius + drone.definition.radius) {
        final Vec2 knockback = (_ball.position - drone.position).normalized;
        _ball.velocity = knockback * 0.75;
        _applyDamage(resetToSpawn: false, reason: 'STAND ENEMIGO');
        return;
      }
    }
  }

  void _applyDamage({required bool resetToSpawn, required String reason}) {
    if (isInvulnerable || _status != GameStatus.playing) return;

    _lives = (_lives - 1).clamp(0, maxLives);
    _comboCount = 0;
    _comboTimer = 0;
    _invulnerableTimer = 1.65;

    _spawnBurst(_ball.position, colorValue: 0xFFFF4D6D, count: 20, speed: 0.7);
    _emit(GameEvent.damageTaken);

    if (resetToSpawn && _level != null) {
      _ball.position = _level!.spawn;
      _ball.velocity = Vec2.zero;
      _ball.trail.clear();
    }

    _showBanner(reason, duration: 1.1);

    if (_lives <= 0) {
      _status = GameStatus.lost;
      _emit(GameEvent.levelLost);
    }
  }

  void _updateEffects(double dt) {
    for (final GameParticle p in _particles) {
      p.update(dt);
    }
    _particles.removeWhere((p) => p.life <= 0);

    for (final EmpWave w in _empWaves) {
      w.update(dt);
    }
    _empWaves.removeWhere((w) => w.life <= 0);
  }

  void _checkWinOrLose() {
    if (_status != GameStatus.playing || _level == null) return;

    if (_timeRemaining <= 0) {
      _status = GameStatus.lost;
      _showBanner('TIEMPO AGOTADO', duration: 1.5);
      _emit(GameEvent.levelLost);
      return;
    }

    if (exitUnlocked &&
        _ball.position.distanceTo(_level!.exitPosition) <=
            _level!.exitRadius + _ball.radius * 0.5) {
      final int timeBonus = (_timeRemaining * 15).round();
      final int lifeBonus = _lives * 120;
      _score += timeBonus + lifeBonus;

      if (_level!.isEndless) {
        _emit(GameEvent.endlessWaveCleared);
        return;
      }

      final double timeRatio = _timeRemaining / _level!.timeLimitSeconds;
      if (_lives == maxLives && timeRatio >= 0.35) {
        _starsEarned = 3;
      } else if (_lives >= 2 && timeRatio >= 0.2) {
        _starsEarned = 2;
      } else {
        _starsEarned = 1;
      }

      _status = GameStatus.won;
      _spawnBurst(
        _level!.exitPosition,
        colorValue: 0xFF00E676,
        count: 30,
        speed: 0.85,
      );
      _emit(GameEvent.levelWon);
    }
  }

  void _spawnBurst(
    Vec2 origin, {
    required int colorValue,
    required int count,
    required double speed,
  }) {
    for (int i = 0; i < count; i++) {
      final double angle = _random.nextDouble() * math.pi * 2;
      final double mag = speed * (0.35 + _random.nextDouble() * 0.65);
      _particles.add(
        GameParticle(
          position: origin,
          velocity: Vec2(math.cos(angle) * mag, math.sin(angle) * mag),
          maxLife: 0.28 + _random.nextDouble() * 0.32,
          radius: 0.006 + _random.nextDouble() * 0.008,
          colorValue: colorValue,
        ),
      );
    }
  }

  void _showBanner(String text, {double duration = 1.2}) {
    _bannerMessage = text;
    _bannerTimer = duration;
  }

  void _emit(GameEvent event) {
    onEvent?.call(event);
  }
}
