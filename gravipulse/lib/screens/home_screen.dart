import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../levels/level_catalog.dart';
import '../services/progress_service.dart';
import '../services/sensor_service.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';
import 'level_select_screen.dart';
import 'sensor_lab_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.sensorService,
    required this.progressService,
  });

  final SensorService sensorService;
  final ProgressService progressService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: progressService,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 14),
                  const Center(
                    child: SizedBox(
                      width: 108,
                      height: 108,
                      child: CustomPaint(painter: _SteelBallEmblemPainter()),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "JOJO'S",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: AppColors.magenta,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'STEEL BALL RUN',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Spin • D4C • Cadaver Santo (Multi-Sensor)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.steelGreen,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _buildProgressSummary(),
                  const SizedBox(height: 22),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LevelSelectScreen(
                            sensorService: sensorService,
                            progressService: progressService,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.flag_rounded, size: 24),
                    label: const Text('CORRER ETAPAS (6 STAGES)'),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.magenta,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => GameScreen(
                            initialLevel: LevelCatalog.generateEndlessWave(1),
                            sensorService: sensorService,
                            progressService: progressService,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.all_inclusive),
                    label: const Text('ROTACION INFINITA'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.steelGreen,
                      side: const BorderSide(color: AppColors.steelGreen),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SensorLabScreen(
                            sensorService: sensorService,
                            onSensitivityChanged:
                                progressService.saveSensitivity,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.sensors),
                    label: const Text('LABORATORIO DE SPIN Y SENSORES'),
                  ),
                  const SizedBox(height: 22),
                  _buildSensorsLegend(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProgressSummary() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _StatItem(
              icon: Icons.star,
              color: AppColors.gold,
              label: 'Estrellas',
              value:
                  '${progressService.totalStars}/${progressService.maxPossibleStars}',
            ),
            _StatItem(
              icon: Icons.emoji_events,
              color: AppColors.magenta,
              label: 'Record Spin',
              value: '${progressService.endlessBestScore}',
            ),
            _StatItem(
              icon: Icons.route,
              color: AppColors.steelGreen,
              label: 'Max Tramo',
              value: '#${progressService.endlessBestWave}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSensorsLegend() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TECNICAS POR SENSORES DEL DISPOSITIVO',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 10),
            _LegendRow(
              color: AppColors.steelGreen,
              title: 'Acelerometro (Steel Ball)',
              desc: 'Inclina tu celular para controlar la bola de Gyro.',
            ),
            SizedBox(height: 6),
            _LegendRow(
              color: AppColors.magenta,
              title: 'Giroscopio (Golden Spin)',
              desc: 'Gira rapido la muneca para romper barreras y aturdir Stands.',
            ),
            SizedBox(height: 6),
            _LegendRow(
              color: AppColors.gold,
              title: 'Magnetometro (Cadaver Santo)',
              desc: 'Orienta el haz dorado para revelar Reliquias ocultas (x2).',
            ),
          ],
        ),
      ),
    );
  }
}

class _SteelBallEmblemPainter extends CustomPainter {
  const _SteelBallEmblemPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double r = size.width * 0.42;

    // Halo dorado del Golden Spin.
    canvas.drawCircle(
      center,
      r * 1.18,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(
      center,
      r * 1.12,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Esfera verde metalica de Gyro Zeppeli.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [
            Color(0xFF9BFFCE),
            AppColors.steelGreen,
            AppColors.steelDark,
          ],
          stops: [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );

    // 6 ranuras/esferas metalicas incrustadas.
    final Paint studFill = Paint()..color = const Color(0xFF063B20);
    final Paint studBorder = Paint()
      ..color = AppColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (int i = 0; i < 6; i++) {
      final double angle = i * math.pi / 3 - math.pi / 6;
      final Offset p = Offset(
        center.dx + math.cos(angle) * r * 0.56,
        center.dy + math.sin(angle) * r * 0.56,
      );
      canvas.drawCircle(p, r * 0.18, studFill);
      canvas.drawCircle(p, r * 0.18, studBorder);
    }

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.title,
    required this.desc,
  });

  final Color color;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(top: 5, right: 8),
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                TextSpan(text: desc),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
