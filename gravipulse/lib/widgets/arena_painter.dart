import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../models/game_models.dart';
import '../models/runtime_entities.dart';
import '../models/sensor_snapshot.dart';
import '../models/vec2.dart';
import '../theme/app_theme.dart';

/// Renderizador 2D tematico de JoJo's: Steel Ball Run a 60 FPS.
class ArenaPainter extends CustomPainter {
  ArenaPainter({
    required this.controller,
    required this.sensor,
  });

  final GameController controller;
  final SensorSnapshot sensor;

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / ArenaBounds.width;
    final double sy = size.height / ArenaBounds.height;
    final double scale = math.min(sx, sy);

    Offset toOffset(Vec2 v) => Offset(v.x * sx, v.y * sy);
    Rect toRect(double l, double t, double w, double h) =>
        Rect.fromLTWH(l * sx, t * sy, w * sx, h * sy);

    // 1. Fondo noche desertica con cuadricula dorada y paralaje del giroscopio.
    _drawBackgroundAndStars(canvas, size);

    if (!controller.hasLevel) return;
    final LevelDefinition level = controller.level;

    // 2. Superficies: Nieve de Montanas Rocosas (hielo) y Arena/Fango de Arizona.
    for (final SurfaceZone zone in level.zones) {
      _drawSurfaceZone(
        canvas,
        toRect(zone.left, zone.top, zone.width, zone.height),
        zone.type,
      );
    }

    // 3. Cono del Radar del Cadaver Santo (magnetometro).
    _drawCorpseRadar(canvas, toOffset(controller.ball.position), scale);

    // 4. Vortices gravitacionales (Tusk / Agujero de rotacion).
    for (final BlackHole hole in level.blackHoles) {
      _drawGravityVortex(canvas, toOffset(hole.position), hole, scale);
    }

    // 5. Grietas Dimensionales de D4C (portales pareados).
    for (final PortalPair portal in level.portals) {
      _drawD4cPortals(
        canvas,
        toOffset(portal.entryA),
        toOffset(portal.entryB),
        portal,
        scale,
      );
    }

    // 6. Meta de la Etapa (Finish Line Portal).
    _drawStageFinish(
      canvas,
      toOffset(level.exitPosition),
      level.exitRadius * scale,
    );

    // 7. Muros del cañon y barreras dimensionales destructibles con Golden Spin.
    for (final WallRect wall in controller.activeWalls) {
      _drawWall(
        canvas,
        toRect(wall.left, wall.top, wall.width, wall.height),
        wall.destructible,
      );
    }

    // 8. Trampas laser temporizadas.
    for (final LaserBeam laser in level.lasers) {
      _drawLaser(
        canvas,
        toOffset(laser.start),
        toOffset(laser.end),
        laser.isActiveAt(controller.elapsedSeconds),
      );
    }

    // 9. Estrellas de Spin y Reliquias ocultas del Cadaver Santo.
    for (final EnergyCore core in level.cores) {
      if (controller.collectedCoreIds.contains(core.id)) continue;
      final bool revealed = controller.revealedCoreIds.contains(core.id);
      _drawCollectible(canvas, toOffset(core.position), core, revealed, scale);
    }

    // 10. Stands Enemigos patrulleros.
    for (final RuntimeDrone drone in controller.drones) {
      _drawEnemyStand(canvas, toOffset(drone.position), drone, scale);
    }

    // 11. Espirales del Golden Spin (EMP) y particulas.
    for (final EmpWave wave in controller.empWaves) {
      _drawGoldenSpinWave(canvas, toOffset(wave.origin), wave, scale);
    }
    for (final GameParticle p in controller.particles) {
      final Paint paint = Paint()
        ..color = Color(p.colorValue).withValues(alpha: p.progress);
      canvas.drawCircle(toOffset(p.position), p.radius * scale, paint);
    }

    // 12. Estela de Rotacion Aurea y la Steel Ball giratoria de Gyro Zeppeli.
    _drawSteelBall(canvas, toOffset, scale);
  }

  void _drawBackgroundAndStars(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0E081C), Color(0xFF1A1030), Color(0xFF140B24)],
      ).createShader(bounds);
    canvas.drawRect(bounds, bgPaint);

    // Cuadricula estilo mapa de la carrera Steel Ball Run.
    final Paint gridPaint = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.055)
      ..strokeWidth = 1;
    const int cols = 8;
    const int rows = 11;
    for (int i = 1; i < cols; i++) {
      final double x = size.width * (i / cols);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (int j = 1; j < rows; j++) {
      final double y = size.height * (j / rows);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Estrellas doradas y blancas con paralaje controlado por el giroscopio.
    final double px =
        (sensor.gyroY * 4.0 + sensor.tiltX * 10.0).clamp(-18.0, 18.0);
    final double py =
        (sensor.gyroX * 4.0 + sensor.tiltY * 10.0).clamp(-18.0, 18.0);

    for (int i = 0; i < 24; i++) {
      final double fx = ((i * 73 + 19) % 100) / 100.0;
      final double fy = ((i * 41 + 37) % 100) / 100.0;
      final double depth = 0.4 + (i % 3) * 0.3;
      final double x = (fx * size.width + px * depth) % size.width;
      final double y = (fy * size.height + py * depth) % size.height;
      final Paint starPaint = Paint()
        ..color = (i.isEven ? AppColors.gold : Colors.white)
            .withValues(alpha: 0.28);
      canvas.drawCircle(Offset(x, y), 1.0 + (i % 2) * 0.9, starPaint);
    }
  }

  void _drawSurfaceZone(Canvas canvas, Rect rect, SurfaceType type) {
    final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    final bool isIce = type == SurfaceType.ice;
    final Color base = isIce ? AppColors.frost : AppColors.sand;

    canvas.drawRRect(
      rrect,
      Paint()..color = base.withValues(alpha: isIce ? 0.16 : 0.20),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = base.withValues(alpha: 0.50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawCorpseRadar(Canvas canvas, Offset center, double scale) {
    final double radius = GameController.radarRange * scale;
    final double startAngle =
        controller.radarAngleRad - GameController.radarHalfConeRad;
    final double sweepAngle = GameController.radarHalfConeRad * 2;
    final Color radarColor =
        controller.magneticBonusActive ? AppColors.gold : AppColors.steelGreen;

    final Rect oval = Rect.fromCircle(center: center, radius: radius);
    final Paint fill = Paint()
      ..shader = RadialGradient(
        colors: [
          radarColor.withValues(
            alpha: controller.magneticBonusActive ? 0.26 : 0.11,
          ),
          radarColor.withValues(alpha: 0.0),
        ],
      ).createShader(oval);
    canvas.drawArc(oval, startAngle, sweepAngle, true, fill);

    final Offset tip = Offset(
      center.dx + math.cos(controller.radarAngleRad) * radius * 0.85,
      center.dy + math.sin(controller.radarAngleRad) * radius * 0.85,
    );
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = radarColor.withValues(alpha: 0.42)
        ..strokeWidth = 1.5,
    );
  }

  void _drawGravityVortex(
    Canvas canvas,
    Offset center,
    BlackHole hole,
    double scale,
  ) {
    final double pullR = hole.pullRadius * scale;
    final double coreR = hole.coreRadius * scale;
    final double t = controller.elapsedSeconds;

    canvas.drawCircle(
      center,
      pullR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.purple.withValues(alpha: 0.30),
            AppColors.purple.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: pullR)),
    );

    canvas.drawCircle(
      center,
      pullR,
      Paint()
        ..color = AppColors.purple.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Doble espiral de gravedad (Tusk / Agujero espacial).
    final Rect outerRing = Rect.fromCircle(center: center, radius: coreR * 1.55);
    canvas.drawArc(
      outerRing,
      t * 3.0,
      math.pi * 1.25,
      false,
      Paint()
        ..color = AppColors.magenta.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: coreR * 1.15),
      -t * 4.2,
      math.pi * 1.1,
      false,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    canvas.drawCircle(center, coreR, Paint()..color = const Color(0xFF06020E));
    canvas.drawCircle(
      center,
      coreR,
      Paint()
        ..color = AppColors.purple
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _drawD4cPortals(
    Canvas canvas,
    Offset a,
    Offset b,
    PortalPair portal,
    double scale,
  ) {
    final Color color = AppColors.magenta;
    final double r = portal.radius * scale;
    final double t = controller.elapsedSeconds;

    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = AppColors.purple.withValues(alpha: 0.18)
        ..strokeWidth = 1.4,
    );

    for (final Offset pos in [a, b]) {
      canvas.drawCircle(
        pos,
        r,
        Paint()..color = AppColors.purple.withValues(alpha: 0.20),
      );
      canvas.drawArc(
        Rect.fromCircle(center: pos, radius: r),
        t * 3.4,
        math.pi * 1.4,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.drawArc(
        Rect.fromCircle(center: pos, radius: r * 0.72),
        -t * 4.0,
        math.pi * 1.2,
        false,
        Paint()
          ..color = AppColors.frost
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        pos,
        r * 0.32,
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  void _drawStageFinish(Canvas canvas, Offset center, double radius) {
    final bool unlocked = controller.exitUnlocked;
    final Color color = unlocked ? AppColors.gold : AppColors.textSecondary;
    final double pulse = 1.0 + math.sin(controller.elapsedSeconds * 5) * 0.08;

    if (unlocked) {
      canvas.drawCircle(
        center,
        radius * 1.4 * pulse,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.26)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    canvas.drawCircle(
      center,
      radius * (unlocked ? pulse : 1.0),
      Paint()..color = color.withValues(alpha: unlocked ? 0.24 : 0.08),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = unlocked ? 3.5 : 2.0,
    );

    // Estrella dorada de meta en el centro del portal de salida.
    _drawStar(
      canvas,
      center,
      radius * 0.56,
      radius * 0.26,
      5,
      Paint()..color = unlocked ? AppColors.gold : color.withValues(alpha: 0.35),
    );
  }

  void _drawWall(Canvas canvas, Rect rect, bool destructible) {
    final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    if (destructible) {
      // Barrera dimensional destructible con Golden Spin.
      canvas.drawRRect(
        rrect,
        Paint()..color = AppColors.magenta.withValues(alpha: 0.30),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = AppColors.magenta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        rect.bottomLeft,
        rect.topRight,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.75)
          ..strokeWidth = 1.6,
      );
    } else {
      canvas.drawRRect(
        rrect,
        Paint()..color = const Color(0xFF24193D),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  void _drawLaser(Canvas canvas, Offset start, Offset end, bool active) {
    final Paint emitterPaint = Paint()
      ..color = active ? AppColors.danger : AppColors.textSecondary;
    canvas.drawCircle(start, 4.5, emitterPaint);
    canvas.drawCircle(end, 4.5, emitterPaint);

    if (active) {
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = AppColors.magenta.withValues(alpha: 0.55)
          ..strokeWidth = 9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.2,
      );
    } else {
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = AppColors.magenta.withValues(alpha: 0.24)
          ..strokeWidth = 1.5,
      );
    }
  }

  void _drawCollectible(
    Canvas canvas,
    Offset center,
    EnergyCore core,
    bool revealed,
    double scale,
  ) {
    final double r = core.radius * scale;
    final double pulse =
        1.0 + math.sin(controller.elapsedSeconds * 6 + center.dx) * 0.12;

    if (core.isPhaseHidden && !revealed) {
      // Reliquia oculta del Cadaver Santo (esperando el radar magnetico).
      canvas.drawCircle(
        center,
        r * 0.95,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _drawStar(
        canvas,
        center,
        r * 0.5,
        r * 0.2,
        4,
        Paint()..color = AppColors.gold.withValues(alpha: 0.28),
      );
      return;
    }

    if (core.isPhaseHidden) {
      // Reliquia del Cadaver Santo revelada (resplandor dorado).
      canvas.drawCircle(
        center,
        r * 1.65 * pulse,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      _drawStar(
        canvas,
        center,
        r * 1.1 * pulse,
        r * 0.45 * pulse,
        5,
        Paint()..color = AppColors.gold,
      );
      canvas.drawCircle(center, r * 0.28, Paint()..color = Colors.white);
      return;
    }

    // Estrella de Spin normal (dorado-esmeralda).
    canvas.drawCircle(
      center,
      r * 1.4 * pulse,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    _drawStar(
      canvas,
      center,
      r * 0.95 * pulse,
      r * 0.42 * pulse,
      4,
      Paint()..color = AppColors.gold,
    );
    canvas.drawCircle(
      center,
      r * 0.32,
      Paint()..color = AppColors.steelGreen,
    );
  }

  void _drawEnemyStand(
    Canvas canvas,
    Offset center,
    RuntimeDrone drone,
    double scale,
  ) {
    final double r = drone.definition.radius * scale;
    final bool stunned = drone.isStunned;
    final Color bodyColor = stunned ? AppColors.steelGreen : AppColors.magenta;

    final Path emblem = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.9, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.9, center.dy)
      ..close();

    canvas.drawPath(
      emblem,
      Paint()..color = bodyColor.withValues(alpha: stunned ? 0.38 : 0.88),
    );
    canvas.drawPath(
      emblem,
      Paint()
        ..color = stunned ? AppColors.gold : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      center,
      r * 0.3,
      Paint()..color = stunned ? AppColors.gold : Colors.white,
    );
  }

  void _drawGoldenSpinWave(
    Canvas canvas,
    Offset origin,
    EmpWave wave,
    double scale,
  ) {
    final double r = wave.currentRadius * scale;
    final double alpha = (1.0 - wave.progress).clamp(0.0, 1.0);

    // Anillo dorado exterior del Golden Spin.
    canvas.drawCircle(
      origin,
      r,
      Paint()
        ..color = AppColors.gold.withValues(alpha: alpha * 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5 * alpha + 1.2,
    );
    // Anillo esmeralda interior.
    canvas.drawCircle(
      origin,
      r * 0.72,
      Paint()
        ..color = AppColors.steelGreen.withValues(alpha: alpha * 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * alpha + 0.8,
    );

    // Espiral de Rotacion Aurea expandiendose.
    final Path spiral = Path();
    const int steps = 28;
    final double rotOffset = wave.progress * math.pi * 4;
    for (int i = 0; i <= steps; i++) {
      final double f = i / steps;
      final double theta = f * math.pi * 3.5 + rotOffset;
      final double sr = f * r;
      final double x = origin.dx + math.cos(theta) * sr;
      final double y = origin.dy + math.sin(theta) * sr;
      if (i == 0) {
        spiral.moveTo(x, y);
      } else {
        spiral.lineTo(x, y);
      }
    }
    canvas.drawPath(
      spiral,
      Paint()
        ..color = AppColors.gold.withValues(alpha: alpha * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawSteelBall(
    Canvas canvas,
    Offset Function(Vec2) toOffset,
    double scale,
  ) {
    final PlayerBall ball = controller.ball;
    final double r = ball.radius * scale;

    // Estela de energia verde-dorada del Spin.
    final int len = ball.trail.length;
    for (int i = 0; i < len; i++) {
      final double t = (i + 1) / (len + 1);
      final Color trailColor = i.isEven ? AppColors.steelGreen : AppColors.gold;
      canvas.drawCircle(
        toOffset(ball.trail[i]),
        r * t * 0.72,
        Paint()..color = trailColor.withValues(alpha: t * 0.34),
      );
    }

    if (controller.isInvulnerable &&
        ((controller.elapsedSeconds * 16).floor().isEven)) {
      return;
    }

    final Offset pos = toOffset(ball.position);

    // Halo dorado sutil cuando el Golden Spin esta cargado al 100%.
    if (controller.isEmpReady) {
      canvas.drawCircle(
        pos,
        r * 1.55,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    } else {
      canvas.drawCircle(
        pos,
        r * 1.35,
        Paint()
          ..color = AppColors.steelGreen.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    // Cuerpo metalico verde de la Steel Ball con degradado 3D.
    final Rect ballRect = Rect.fromCircle(center: pos, radius: r);
    canvas.drawCircle(
      pos,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [
            Color(0xFF9BFFCE),
            AppColors.steelGreen,
            AppColors.steelDark,
          ],
          stops: [0.0, 0.52, 1.0],
        ).createShader(ballRect),
    );

    // 6 ranuras/esferas metalicas caracteristicas de la Steel Ball girando!
    final double spinAngle =
        controller.elapsedSeconds * (3.2 + ball.velocity.length * 10.5);
    final Paint studPaint = Paint()
      ..color = const Color(0xFF063B20).withValues(alpha: 0.78);
    final Paint studHighlight = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    for (int i = 0; i < 6; i++) {
      final double angle = spinAngle + (i * math.pi / 3);
      final Offset studPos = Offset(
        pos.dx + math.cos(angle) * r * 0.56,
        pos.dy + math.sin(angle) * r * 0.56,
      );
      canvas.drawCircle(studPos, r * 0.19, studPaint);
      canvas.drawCircle(studPos, r * 0.19, studHighlight);
    }

    // Borde metalico dorado/esmeralda.
    canvas.drawCircle(
      pos,
      r,
      Paint()
        ..color = controller.isEmpReady ? AppColors.gold : Colors.white70
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _drawStar(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double innerRadius,
    int points,
    Paint paint,
  ) {
    final Path path = Path();
    final double step = math.pi / points;
    for (int i = 0; i < points * 2; i++) {
      final double r = i.isEven ? outerRadius : innerRadius;
      final double angle = i * step - math.pi / 2;
      final double x = center.dx + math.cos(angle) * r;
      final double y = center.dy + math.sin(angle) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ArenaPainter oldDelegate) => true;
}
