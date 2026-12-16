import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class GForceGauge extends StatelessWidget {
  const GForceGauge({
    super.key,
    required this.currentG,
    required this.thresholdG,
    required this.peakG,
    required this.angularVelocity,
    required this.isVerifying,
  });

  final double currentG;
  final double thresholdG;
  final double peakG;
  final double angularVelocity;
  final bool isVerifying;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalized = (currentG / (thresholdG * 1.4)).clamp(0.0, 1.0);
    final Color barColor = currentG >= thresholdG
        ? AppTheme.emergencyRed
        : currentG >= thresholdG * 0.7
        ? AppTheme.warningAmber
        : AppTheme.safeGreen;

    return Semantics(
      container: true,
      label:
          'Telemetría en tiempo real: aceleración ${currentG.toStringAsFixed(2)} G, '
          'umbral ${thresholdG.toStringAsFixed(1)} G, '
          'giroscopio ${angularVelocity.toStringAsFixed(1)} radianes por segundo, '
          'pico de sesión ${peakG.toStringAsFixed(1)} G'
          '${isVerifying ? ', verificando impacto' : ''}.',
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.sensors, color: barColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Telemetría en Tiempo Real',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (isVerifying) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEDD5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFDBA74)),
                        ),
                        child: const Text(
                          'Verificando impacto...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF9A3412),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Aceleración',
                      value: '${currentG.toStringAsFixed(2)} G',
                      subtitle: 'Umbral ${thresholdG.toStringAsFixed(1)} G',
                      accent: barColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricTile(
                      label: 'Giroscopio',
                      value: '${angularVelocity.toStringAsFixed(1)} rad/s',
                      subtitle: 'Pico ${peakG.toStringAsFixed(1)} G',
                      accent: AppTheme.infoBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: normalized,
                  minHeight: 10,
                  color: barColor,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accent,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
