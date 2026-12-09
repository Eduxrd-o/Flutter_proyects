import 'package:material_ui/material_ui.dart';

import '../levels/level_catalog.dart';
import '../models/game_models.dart';
import '../services/progress_service.dart';
import '../services/sensor_service.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';

class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({
    super.key,
    required this.sensorService,
    required this.progressService,
  });

  final SensorService sensorService;
  final ProgressService progressService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ETAPAS STEEL BALL RUN',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4),
        ),
      ),
      body: AnimatedBuilder(
        animation: progressService,
        builder: (context, _) {
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: LevelCatalog.campaignLevels.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final LevelDefinition level = LevelCatalog.campaignLevels[index];
              final bool unlocked = progressService.isLevelUnlocked(level.id);
              final int stars = progressService.starsForLevel(level.id);
              final int bestScore = progressService.bestScoreForLevel(level.id);

              return _LevelCard(
                level: level,
                unlocked: unlocked,
                stars: stars,
                bestScore: bestScore,
                onTap: unlocked
                    ? () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GameScreen(
                              initialLevel: level,
                              sensorService: sensorService,
                              progressService: progressService,
                            ),
                          ),
                        );
                      }
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.unlocked,
    required this.stars,
    required this.bestScore,
    required this.onTap,
  });

  final LevelDefinition level;
  final bool unlocked;
  final int stars;
  final int bestScore;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: unlocked ? 1.0 : 0.48,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (unlocked ? AppColors.cyan : AppColors.textSecondary)
                        .withValues(alpha: 0.16),
                    border: Border.all(
                      color: unlocked ? AppColors.cyan : AppColors.textSecondary,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: unlocked
                        ? Text(
                            '${level.id}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppColors.cyan,
                            ),
                          )
                        : const Icon(Icons.lock, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        level.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        level.subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (int i = 1; i <= 3; i++)
                            Icon(
                              i <= stars ? Icons.star : Icons.star_border,
                              size: 18,
                              color: i <= stars
                                  ? AppColors.gold
                                  : AppColors.textSecondary,
                            ),
                          const SizedBox(width: 12),
                          if (bestScore > 0)
                            Text(
                              'Record: $bestScore',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.emerald,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  unlocked ? Icons.play_arrow_rounded : Icons.lock_outline,
                  color: unlocked ? AppColors.cyan : AppColors.textSecondary,
                  size: 30,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
