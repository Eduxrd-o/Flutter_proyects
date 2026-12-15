import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/ui/widgets/g_force_gauge.dart';
import 'package:crash_sos/ui/widgets/severity_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MonitorScreen extends StatelessWidget {
  const MonitorScreen({super.key, required this.onNavigateToProfile});

  final VoidCallback onNavigateToProfile;

  @override
  Widget build(BuildContext context) {
    final monitor = context.watch<MonitorController>();
    final profileCtrl = context.watch<ProfileController>();
    final theme = Theme.of(context);

    final bool isActive = monitor.isMonitoring;
    final Color statusColor = monitor.sensorUnavailable
        ? AppTheme.warningAmber
        : isActive
            ? AppTheme.safeGreen
            : theme.colorScheme.outline;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        if (!profileCtrl.profile.hasContacts)
          Card(
            color: AppTheme.warningAmber.withValues(alpha: 0.12),
            child: ListTile(
              leading: const Icon(
                Icons.person_add_alt_1,
                color: AppTheme.warningAmber,
              ),
              title: const Text(
                'Configura tu contacto de emergencia',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'Aún no tienes contactos SOS guardados. Si ocurre una alerta, se usará el 911 por defecto.',
              ),
              trailing: TextButton(
                onPressed: onNavigateToProfile,
                child: const Text('Configurar'),
              ),
            ),
          ),
        if (monitor.pendingModerateWarning != null) ...[
          const SizedBox(height: 8),
          Card(
            color: AppTheme.warningAmber.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.health_and_safety, color: AppTheme.warningAmber),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Impacto moderado detectado — ¿Estás bien?',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      SeverityBadge(
                        severity: monitor.pendingModerateWarning!.severity,
                        score: monitor.pendingModerateWarning!.severityScore,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(monitor.pendingModerateWarning!.reason),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: monitor.dismissModerateWarning,
                          child: const Text('Estoy bien'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.emergencyRed,
                          ),
                          onPressed: monitor.escalateModerateWarningToSos,
                          child: const Text('Pedir SOS'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        // Tarjeta principal de escudo SOS
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: statusColor.withValues(alpha: 0.15),
                      child: Icon(
                        isActive ? Icons.shield : Icons.shield_outlined,
                        color: statusColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            monitor.sensorUnavailable
                                ? 'Sensores no disponibles'
                                : isActive
                                    ? 'Escudo Crash SOS Activo'
                                    : 'Monitoreo en Pausa',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            monitor.sensorWarning ??
                                (isActive
                                    ? 'Analizando acelerómetro${monitor.gyroscopeAvailable ? ' y giroscopio' : ''} en vivo.'
                                    : 'Activa el monitoreo al iniciar tu recorrido en bici, moto o auto.'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              isActive ? theme.colorScheme.secondary : AppTheme.safeGreen,
                        ),
                        onPressed: monitor.toggleMonitoring,
                        icon: Icon(
                          isActive ? Icons.pause_circle_outline : Icons.play_arrow_rounded,
                        ),
                        label: Text(isActive ? 'Pausar escudo' : 'Activar escudo'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emergencyRed,
                      ),
                      onPressed: monitor.triggerManualSos,
                      icon: const Icon(Icons.sos_rounded),
                      label: const Text('SOS'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GForceGauge(
          currentG: monitor.currentGForce,
          thresholdG: monitor.sensitivityProfile.gThreshold,
          peakG: monitor.peakSessionGForce,
          angularVelocity: monitor.currentAngularVelocity,
          isVerifying: monitor.isVerifyingPostImpact,
        ),
        const SizedBox(height: 12),
        // Selector de sensibilidad
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Perfil de Sensibilidad',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  monitor.sensitivityProfile.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<SensitivityProfile>(
                  segments: SensitivityProfile.values
                      .map(
                        (profile) => ButtonSegment<SensitivityProfile>(
                          value: profile,
                          label: Text(
                            profile.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  selected: {monitor.sensitivityProfile},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      monitor.setSensitivityProfile(selection.first);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        if (monitor.lastStatusFeedback != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    monitor.lastStatusFeedback!,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Panel de simulación controlada para laboratorio / sustentación
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.science_outlined, color: AppTheme.infoBlue),
            title: const Text(
              'Simulador de Pruebas (Laboratorio)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'Inyecta lecturas al motor de detección sin golpear el teléfono',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Text(
                'Cada escenario ejecuta la regla de negocio real (pico G + giroscopio + ventana post-impacto de 2.5 s).',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.emergencyRed,
                  ),
                  onPressed: monitor.simulateCriticalImpact,
                  icon: const Icon(Icons.car_crash_outlined),
                  label: const Text('Simular impacto crítico (dispara SOS)'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: monitor.simulateModerateFall,
                  icon: const Icon(Icons.warning_amber_rounded),
                  label: const Text('Simular caída moderada (verificación)'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: monitor.simulatePocketFalsePositive,
                  icon: const Icon(Icons.filter_alt_outlined),
                  label: const Text('Simular falso positivo (bolsillo/bache)'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
