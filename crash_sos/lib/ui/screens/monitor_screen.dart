import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/ui/widgets/g_force_gauge.dart';
import 'package:crash_sos/ui/widgets/severity_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key, required this.onNavigateToProfile});

  final VoidCallback onNavigateToProfile;

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isShowingLocationDialog = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeShowLocationWarningDialog(MonitorController monitor) {
    final failure = monitor.unacknowledgedLocationWarning;
    if (failure == null || _isShowingLocationDialog) return;
    monitor.acknowledgeLocationWarning();
    _isShowingLocationDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _isShowingLocationDialog = false;
        return;
      }
      final isGpsDisabled = failure is LocationDisabledFailure;
      try {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  isGpsDisabled ? Icons.gps_off : Icons.location_off_outlined,
                  color: AppTheme.warningAmber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isGpsDisabled
                        ? 'Ubicación desactivada'
                        : 'Permiso de ubicación requerido',
                  ),
                ),
              ],
            ),
            content: Text(
              'El escudo inercial (acelerómetro y giroscopio) ya está activo y detectando impactos, '
              'pero sin GPS las alertas SOS no incluirán tus coordenadas ni el hospital más cercano.\n\n'
              '${failure.message}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Continuar solo con sensores'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (isGpsDisabled) {
                    monitor.openLocationSettings();
                  } else {
                    monitor.openAppSettings();
                  }
                },
                icon: Icon(
                  isGpsDisabled ? Icons.location_on : Icons.settings,
                  size: 18,
                ),
                label: Text(
                  isGpsDisabled ? 'Activar ubicación' : 'Abrir ajustes',
                ),
              ),
            ],
          ),
        );
      } finally {
        _isShowingLocationDialog = false;
      }
    });
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _showFeedbackSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final monitor = context.watch<MonitorController>();
    final profileCtrl = context.watch<ProfileController>();
    final theme = Theme.of(context);
    _maybeShowLocationWarningDialog(monitor);

    final bool isActive = monitor.isMonitoring;
    final AppFailure? locationPrecheckFailure = monitor.locationPrecheckFailure;
    final Color statusColor = monitor.sensorUnavailable
        ? AppTheme.warningAmber
        : isActive
        ? AppTheme.safeGreen
        : theme.colorScheme.outline;

    return ListView(
      controller: _scrollController,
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
                onPressed: widget.onNavigateToProfile,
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.health_and_safety,
                            color: AppTheme.warningAmber,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Impacto moderado detectado — ¿Estás bien?',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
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
        if (isActive && locationPrecheckFailure != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.warningAmber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.warningAmber.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      locationPrecheckFailure is LocationDisabledFailure
                          ? Icons.gps_off
                          : Icons.location_off_outlined,
                      color: AppTheme.warningAmber,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Escudo activo sin GPS: ${locationPrecheckFailure.message}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      if (locationPrecheckFailure is LocationDisabledFailure) {
                        monitor.openLocationSettings();
                      } else {
                        monitor.openAppSettings();
                      }
                    },
                    icon: Icon(
                      locationPrecheckFailure is LocationDisabledFailure
                          ? Icons.location_on
                          : Icons.settings,
                      size: 16,
                    ),
                    label: Text(
                      locationPrecheckFailure is LocationDisabledFailure
                          ? 'Activar ubicación'
                          : 'Abrir ajustes',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (monitor.lastStatusFeedback != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.6,
              ),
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
                          backgroundColor: isActive
                              ? theme.colorScheme.secondary
                              : AppTheme.safeGreen,
                          disabledBackgroundColor:
                              (isActive
                                      ? theme.colorScheme.secondary
                                      : AppTheme.safeGreen)
                                  .withValues(alpha: 0.65),
                          disabledForegroundColor: Colors.white,
                        ),
                        onPressed: monitor.isTogglingMonitor
                            ? null
                            : monitor.toggleMonitoring,
                        icon: monitor.isTogglingMonitor
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                isActive
                                    ? Icons.pause_circle_outline
                                    : Icons.play_arrow_rounded,
                              ),
                        label: Text(
                          monitor.isTogglingMonitor
                              ? (isActive ? 'Pausando...' : 'Activando...')
                              : (isActive ? 'Pausar escudo' : 'Activar escudo'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<SensitivityProfile>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      ),
                    ),
                    segments: SensitivityProfile.values
                        .map(
                          (profile) => ButtonSegment<SensitivityProfile>(
                            value: profile,
                            label: Text(
                              profile.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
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
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Panel de simulación controlada para laboratorio / sustentación
        Card(
          child: ExpansionTile(
            leading: const Icon(
              Icons.science_outlined,
              color: AppTheme.infoBlue,
            ),
            title: const Text(
              'Simulador de Pruebas (Laboratorio)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'Inyecta lecturas al motor de detección sin golpear el teléfono',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                'Cada escenario ejecuta la regla de negocio real (pico G + giroscopio + ventana post-impacto de 2.5 s).',
                style: theme.textTheme.bodySmall,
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
                  onPressed: () {
                    monitor.simulateModerateFall();
                    _scrollToTop();
                    _showFeedbackSnackBar(
                      monitor.lastStatusFeedback ?? 'Caída moderada simulada: revisa la tarjeta "¿Estás bien?" en la parte superior.',
                    );
                  },
                  icon: const Icon(Icons.warning_amber_rounded),
                  label: const Text('Simular caída moderada (verificación)'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    monitor.simulatePocketFalsePositive();
                    _scrollToTop();
                    _showFeedbackSnackBar(
                      monitor.lastStatusFeedback ?? 'Falso positivo filtrado: no se activó la alerta SOS.',
                    );
                  },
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
