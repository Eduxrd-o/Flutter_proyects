import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/ui/widgets/severity_badge.dart';
import 'package:crash_sos/ui/widgets/state_feedback_view.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<HistoryController>();
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    if (ctrl.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (ctrl.incidents.isEmpty) {
      if (ctrl.error == null) {
        return const StateFeedbackView(
          icon: Icons.history_toggle_off,
          title: 'Sin incidentes registrados',
          message:
              'Aquí aparecerán los impactos evaluados, alertas enviadas, cancelaciones y falsos positivos filtrados por el motor de detección.',
        );
      }
      return Column(
        children: [
          _HistoryErrorBanner(message: ctrl.error!),
          const Expanded(
            child: StateFeedbackView(
              icon: Icons.history_toggle_off,
              title: 'Sin incidentes registrados',
              message:
                  'Aquí aparecerán los impactos evaluados, alertas enviadas, cancelaciones y falsos positivos filtrados por el motor de detección.',
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (ctrl.error != null) _HistoryErrorBanner(message: ctrl.error!),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${ctrl.incidents.length} evento(s) registrados',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => _confirmClear(context, ctrl),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Limpiar'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: ctrl.incidents.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final record = ctrl.incidents[index];
              return _IncidentCard(
                record: record,
                formattedDate: dateFormat.format(record.timestamp),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    HistoryController ctrl,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpiar historial'),
        content: const Text(
          '¿Deseas eliminar todos los incidentes guardados localmente?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.emergencyRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ctrl.clearAll();
    }
  }
}

class _HistoryErrorBanner extends StatelessWidget {
  const _HistoryErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.warningAmber.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppTheme.warningAmber.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.warningAmber,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({
    required this.record,
    required this.formattedDate,
  });

  final IncidentRecord record;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color outcomeColor = switch (record.outcome) {
      IncidentOutcome.dispatched => AppTheme.emergencyRed,
      IncidentOutcome.cancelledByUser => AppTheme.safeGreen,
      IncidentOutcome.warningLogged => AppTheme.warningAmber,
      IncidentOutcome.falsePositiveFiltered => AppTheme.infoBlue,
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showDetailSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SeverityBadge(
                          severity: record.severity,
                          score: record.severityScore,
                        ),
                        if (record.isSimulated)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.infoBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Simulado',
                              style: TextStyle(
                                color: AppTheme.infoBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      formattedDate,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                record.outcome.label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: outcomeColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                record.reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.speed,
                    size: 15,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Pico: ${record.peakGForce.toStringAsFixed(1)} G • '
                      '${record.peakAngularVelocity.toStringAsFixed(1)} rad/s',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetailSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Detalle del Incidente',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    SeverityBadge(
                      severity: record.severity,
                      score: record.severityScore,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _DetailRow('Fecha y hora', formattedDate),
              _DetailRow('Resultado', record.outcome.label),
              _DetailRow(
                'Aceleración pico',
                '${record.peakGForce.toStringAsFixed(2)} G',
              ),
              _DetailRow(
                'Velocidad angular',
                '${record.peakAngularVelocity.toStringAsFixed(2)} rad/s',
              ),
              if (record.address != null)
                _DetailRow('Dirección', record.address!),
              if (record.hasLocation)
                _DetailRow(
                  'Coordenadas',
                  '${record.latitude!.toStringAsFixed(5)}, ${record.longitude!.toStringAsFixed(5)}',
                ),
              if (record.nearestHospitalName != null)
                _DetailRow('Centro cercano', record.nearestHospitalName!),
              const SizedBox(height: 8),
              Text(
                'Evaluación del motor:',
                style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(record.reason),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
