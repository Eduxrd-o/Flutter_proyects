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
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.cyan.withValues(alpha: 0.35),
                            AppColors.magenta.withValues(alpha: 0.08),
                          ],
                        ),
                        border: Border.all(color: AppColors.cyan, width: 2.2),
                      ),
                      child: const Icon(
                        Icons.blur_circular,
                        size: 56,
                        color: AppColors.cyan,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'GRAVIPULSE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Laberinto Cuantico Multi-Sensor',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.cyan,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildProgressSummary(),
                  const SizedBox(height: 24),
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
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: const Text('JUGAR CAMPANA (6 NIVELES)'),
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
                    label: const Text('MODO INFINITO'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.cyan,
                      side: const BorderSide(color: AppColors.cyan),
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
                    label: const Text('LABORATORIO Y CALIBRACION'),
                  ),
                  const SizedBox(height: 24),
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
              label: 'Record Infinito',
              value: '${progressService.endlessBestScore}',
            ),
            _StatItem(
              icon: Icons.waves,
              color: AppColors.emerald,
              label: 'Max Oleada',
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
              'CONTROLES POR SENSORES',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 10),
            _LegendRow(
              color: AppColors.cyan,
              title: 'Acelerometro',
              desc: 'Inclina el dispositivo para impulsar la esfera.',
            ),
            SizedBox(height: 6),
            _LegendRow(
              color: AppColors.magenta,
              title: 'Giroscopio',
              desc: 'Giro rapido de muneca para lanzar el Pulso EMP.',
            ),
            SizedBox(height: 6),
            _LegendRow(
              color: AppColors.gold,
              title: 'Magnetometro',
              desc: 'Apunta el radar para revelar cristales ocultos (x2).',
            ),
          ],
        ),
      ),
    );
  }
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
