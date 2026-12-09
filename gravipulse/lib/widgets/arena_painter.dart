import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../models/game_models.dart';
import '../models/runtime_entities.dart';
import '../models/sensor_snapshot.dart';
import '../models/vec2.dart';
import '../theme/app_theme.dart';

/// Renderizador 2D Neon Sci-Fi a 60 FPS para toda la arena de GraviPulse.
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

    // 1. Fondo espacial con cuadricula y paralaje impulsado por el giroscopio.
    _drawBackgroundAndStars(canvas, size);

    if (!controller.hasLevel) return;
    final LevelDefinition level = controller.level;

    // 2. Zonas de superficie (hielo y fango).
    for (final SurfaceZone zone in level.zones) {
      _drawSurfaceZone(canvas, toRect(zone.left, zone.top, zone.width, zone.height), zone.type);
    }

    // 3. Cono del Radar Magnetico (magnetometro) proyectado desde la esfera.
    _drawMagneticRadar(canvas, toOffset(controller.ball.position), scale);

    // 4. Agujeros negros con anillos de acrecion giratorios.
    for (final BlackHole hole in level.blackHoles) {
      _drawBlackHole(canvas, toOffset(hole.position), hole, scale);
    }

    // 5. Portales pareados de teletransporte.
    for (final PortalPair portal in level.portals) {
      _drawPortalPair(canvas, toOffset(portal.entryA), toOffset(portal.entryB), portal, scale);
    }

    // 6. Portal de salida (bloqueado o abierto).
    _drawExitPortal(canvas, toOffset(level.exitPosition), level.exitRadius * scale);

    // 7. Muros solidos y barreras destructibles de cristal.
    for (final WallRect wall in controller.activeWalls) {
      _drawWall(canvas, toRect(wall.left, wall.top, wall.width, wall.height), wall.destructible);
    }

    // 8. Laseres temporizados.
    for (final LaserBeam laser in level.lasers) {
      _drawLaser(
        canvas,
        toOffset(laser.start),
        toOffset(laser.end),
        laser.isActiveAt(controller.elapsedSeconds),
      );
    }

    // 9. Nucleos de energia y cristales de fase ocultos.
    for (final EnergyCore core in level.cores) {
      if (controller.collectedCoreIds.contains(core.id)) continue;
      final bool revealed = controller.revealedCoreIds.contains(core.id);
      _drawCore(canvas, toOffset(core.position), core, revealed, scale);
    }

    // 10. Drones patrulleros.
    for (final RuntimeDrone drone in controller.drones) {
      _drawDrone(canvas, toOffset(drone.position), drone, scale);
    }

    // 11. Ondas expansivas EMP y particulas.
    for (final EmpWave wave in controller.empWaves) {
      _drawEmpWave(canvas, toOffset(wave.origin), wave, scale);
    }
    for (final GameParticle p in controller.particles) {
      final Paint paint = Paint()
        ..color = Color(p.colorValue).withValues(alpha: p.progress);
      canvas.drawCircle(toOffset(p.position), p.radius * scale, paint);
    }

    // 12. Estela y esfera cuantica del jugador.
    _drawPlayerBall(canvas, toOffset, scale);
  }

  void _drawBackgroundAndStars(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF060A14), Color(0xFF0D1528)],
      ).createShader(bounds);
    canvas.drawRect(bounds, bgPaint);

    // Cuadricula sutil neon.
    final Paint gridPaint = Paint()
      ..color = AppColors.cyan.withValues(alpha: 0.055)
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

    // Estrellas con paralaje sutil controlado por giroscopio + inclinacion.
    final double px = (sensor.gyroY * 4.0 + sensor.tiltX * 10.0).clamp(-18.0, 18.0);
    final double py = (sensor.gyroX * 4.0 + sensor.tiltY * 10.0).clamp(-18.0, 18.0);
    final Paint starPaint = Paint()..color = Colors.white.withValues(alpha: 0.25);

    for (int i = 0; i < 24; i++) {
      final double fx = ((i * 73 + 19) % 100) / 100.0;
      final double fy = ((i * 41 + 37) % 100) / 100.0;
      final double depth = 0.4 + (i % 3) * 0.3;
      final double x = (fx * size.width + px * depth) % size.width;
      final double y = (fy * size.height + py * depth) % size.height;
      canvas.drawCircle(Offset(x, y), 1.0 + (i % 2) * 0.8, starPaint);
    }
  }

  void _drawSurfaceZone(Canvas canvas, Rect rect, SurfaceType type) {
    final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    final bool isIce = type == SurfaceType.ice;
    final Color base = isIce ? AppColors.cyan : const Color(0xFFD97706);

    canvas.drawRRect(
      rrect,
      Paint()..color = base.withValues(alpha: isIce ? 0.14 : 0.18),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = base.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawMagneticRadar(Canvas canvas, Offset center, double scale) {
    final double radius = GameController.radarRange * scale;
    final double startAngle =
        controller.radarAngleRad - GameController.radarHalfConeRad;
    final double sweepAngle = GameController.radarHalfConeRad * 2;
    final Color radarColor =
        controller.magneticBonusActive ? AppColors.gold : AppColors.cyan;

    final Rect oval = Rect.fromCircle(center: center, radius: radius);
    final Paint fill = Paint()
      ..shader = RadialGradient(
        colors: [
          radarColor.withValues(alpha: controller.magneticBonusActive ? 0.24 : 0.12),
          radarColor.withValues(alpha: 0.0),
        ],
      ).createShader(oval);
    canvas.drawArc(oval, startAngle, sweepAngle, true, fill);

    // Linea central del haz del magnetometro.
    final Offset tip = Offset(
      center.dx + math.cos(controller.radarAngleRad) * radius * 0.85,
      center.dy + math.sin(controller.radarAngleRad) * radius * 0.85,
    );
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = radarColor.withValues(alpha: 0.35)
        ..strokeWidth = 1.4,
    );
  }

  void _drawBlackHole(Canvas canvas, Offset center, BlackHole hole, double scale) {
    final double pullR = hole.pullRadius * scale;
    final double coreR = hole.coreRadius * scale;
    final double t = controller.elapsedSeconds;

    // Halo gravitatorio exterior.
    canvas.drawCircle(
      center,
      pullR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.purple.withValues(alpha: 0.28),
            AppColors.purple.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: pullR)),
    );

    canvas.drawCircle(
      center,
      pullR,
      Paint()
        ..color = AppColors.purple.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Anillo de acrecion giratorio.
    final Rect ringRect = Rect.fromCircle(center: center, radius: coreR * 1.45);
    canvas.drawArc(
      ringRect,
      t * 2.6,
      math.pi * 1.35,
      false,
      Paint()
        ..color = AppColors.magenta.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Nucleo oscuro del agujero negro.
    canvas.drawCircle(center, coreR, Paint()..color = const Color(0xFF04030A));
    canvas.drawCircle(
      center,
      coreR,
      Paint()
        ..color = AppColors.purple
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _drawPortalPair(
    Canvas canvas,
    Offset a,
    Offset b,
    PortalPair portal,
    double scale,
  ) {
    final Color color = Color(portal.colorValue);
    final double r = portal.radius * scale;
    final double t = controller.elapsedSeconds;

    // Linea energetica tenue conectando ambos portales.
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = color.withValues(alpha: 0.14)
        ..strokeWidth = 1.2,
    );

    for (final Offset pos in [a, b]) {
      canvas.drawCircle(pos, r, Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawArc(
        Rect.fromCircle(center: pos, radius: r),
        t * 3.2,
        math.pi * 1.5,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.drawCircle(
        pos,
        r * 0.42,
        Paint()..color = Colors.white.withValues(alpha: 0.65),
      );
    }
  }

  void _drawExitPortal(Canvas canvas, Offset center, double radius) {
    final bool unlocked = controller.exitUnlocked;
    final Color color = unlocked ? AppColors.emerald : AppColors.textSecondary;
    final double pulse = 1.0 + math.sin(controller.elapsedSeconds * 5) * 0.08;

    if (unlocked) {
      canvas.drawCircle(
        center,
        radius * 1.35 * pulse,
        Paint()
          ..color = AppColors.emerald.withValues(alpha: 0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    canvas.drawCircle(
      center,
      radius * (unlocked ? pulse : 1.0),
      Paint()..color = color.withValues(alpha: unlocked ? 0.25 : 0.08),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = unlocked ? 3.5 : 2.0,
    );
    canvas.drawCircle(
      center,
      radius * 0.35,
      Paint()..color = unlocked ? Colors.white : color.withValues(alpha: 0.35),
    );
  }

  void _drawWall(Canvas canvas, Rect rect, bool destructible) {
    final RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    if (destructible) {
      canvas.drawRRect(
        rrect,
        Paint()..color = AppColors.magenta.withValues(alpha: 0.28),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = AppColors.magenta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      // Grieta energetica diagonal indicando que es rompible con EMP.
      canvas.drawLine(
        rect.bottomLeft,
        rect.topRight,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = 1.4,
      );
    } else {
      canvas.drawRRect(
        rrect,
        Paint()..color = const Color(0xFF1A2847),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = AppColors.cyan.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  void _drawLaser(Canvas canvas, Offset start, Offset end, bool active) {
    // Nodos emisores en ambos extremos.
    final Paint emitterPaint = Paint()
      ..color = active ? AppColors.danger : AppColors.textSecondary;
    canvas.drawCircle(start, 4.5, emitterPaint);
    canvas.drawCircle(end, 4.5, emitterPaint);

    if (active) {
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = AppColors.danger.withValues(alpha: 0.45)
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
          ..color = AppColors.danger.withValues(alpha: 0.22)
          ..strokeWidth = 1.5,
      );
    }
  }

  void _drawCore(
    Canvas canvas,
    Offset center,
    EnergyCore core,
    bool revealed,
    double scale,
  ) {
    final double r = core.radius * scale;
    final double pulse = 1.0 + math.sin(controller.elapsedSeconds * 6 + center.dx) * 0.12;

    if (core.isPhaseHidden && !revealed) {
      // Silueta tenue indicando una anomalia que requiere el haz del magnetometro.
      canvas.drawCircle(
        center,
        r * 0.9,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(
        center,
        r * 0.25,
        Paint()..color = AppColors.gold.withValues(alpha: 0.25),
      );
      return;
    }

    final Color color = core.isPhaseHidden ? AppColors.gold : AppColors.emerald;
    canvas.drawCircle(
      center,
      r * 1.4 * pulse,
      Paint()
        ..color = color.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(center, r * 0.82 * pulse, Paint()..color = color);
    canvas.drawCircle(center, r * 0.35, Paint()..color = Colors.white);
  }

  void _drawDrone(Canvas canvas, Offset center, RuntimeDrone drone, double scale) {
    final double r = drone.definition.radius * scale;
    final bool stunned = drone.isStunned;
    final Color bodyColor = stunned ? AppColors.purple : AppColors.danger;

    final Path diamond = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();

    canvas.drawPath(
      diamond,
      Paint()..color = bodyColor.withValues(alpha: stunned ? 0.45 : 0.85),
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..color = stunned ? AppColors.gold : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      center,
      r * 0.28,
      Paint()..color = stunned ? AppColors.gold : Colors.white,
    );
  }

  void _drawEmpWave(Canvas canvas, Offset origin, EmpWave wave, double scale) {
    final double r = wave.currentRadius * scale;
    final double alpha = (1.0 - wave.progress).clamp(0.0, 1.0);
    canvas.drawCircle(
      origin,
      r,
      Paint()
        ..color = AppColors.magenta.withValues(alpha: alpha * 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5 * alpha + 1.0,
    );
  }

  void _drawPlayerBall(
    Canvas canvas,
    Offset Function(Vec2) toOffset,
    double scale,
  ) {
    final PlayerBall ball = controller.ball;
    final double r = ball.radius * scale;

    // Estela de energia decreciente.
    final int len = ball.trail.length;
    for (int i = 0; i < len; i++) {
      final double t = (i + 1) / (len + 1);
      canvas.drawCircle(
        toOffset(ball.trail[i]),
        r * t * 0.72,
        Paint()..color = AppColors.cyan.withValues(alpha: t * 0.30),
      );
    }

    // Parpadeo visual durante invulnerabilidad tras recibir dano.
    if (controller.isInvulnerable &&
        ((controller.elapsedSeconds * 16).floor().isEven)) {
      return;
    }

    final Offset pos = toOffset(ball.position);
    canvas.drawCircle(
      pos,
      r * 1.6,
      Paint()
        ..color = AppColors.cyan.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(pos, r, Paint()..color = AppColors.cyan);
    canvas.drawCircle(pos, r * 0.48, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant ArenaPainter oldDelegate) => true;
}
