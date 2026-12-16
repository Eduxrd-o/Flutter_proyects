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
          message: 'Aquí aparecerán los impactos evaluados, alertas enviadas, cancelaciones y falsos positivos filtrados por el motor de detección.',
        );
      }
      return Column(
        children: [
          _HistoryErrorBanner(message: ctrl.error!),
          const Expanded(
            child: StateFeedbackView(
              icon: Icons.history_toggle_off,
              title: 'Sin incidentes registrados',
              message: 'Aquí aparecerán los impactos evaluados, alertas enviadas, cancelaciones y falsos positivos filtrados por el motor de detección.',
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
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({required this.record, required this.formattedDate});

  final IncidentRecord record;
  final String formattedDate;

  (Color fg, Color bg, Color border) _outcomePalette(IncidentOutcome outcome) =>
      switch (outcome) {
        IncidentOutcome.dispatched => (
          const Color(0xFFB91C1C),
          const Color(0xFFFEE2E2),
          const Color(0xFFFCA5A5),
        ),
        IncidentOutcome.cancelledByUser => (
          const Color(0xFF166534),
          const Color(0xFFDCFCE7),
          const Color(0xFF86EFAC),
        ),
        IncidentOutcome.warningLogged => (
          const Color(0xFF9A3412),
          const Color(0xFFFFEDD5),
          const Color(0xFFFDBA74),
        ),
        IncidentOutcome.falsePositiveFiltered => (
          const Color(0xFF1E40AF),
          const Color(0xFFDBEAFE),
          const Color(0xFF93C5FD),
        ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (outcomeFg, outcomeBg, outcomeBorder) = _outcomePalette(
      record.outcome,
    );

    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: const Color(0x1F0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.cardBorder, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showDetailSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(15),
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
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF93C5FD),
                              ),
                            ),
                            child: const Text(
                              'Simulado',
                              style: TextStyle(
                                color: Color(0xFF1E3A8A),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      formattedDate,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: outcomeBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: outcomeBorder),
                ),
                child: Text(
                  record.outcome.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: outcomeFg,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                record.reason,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.speed,
                      size: 16,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Pico: ${record.peakGForce.toStringAsFixed(1)} G • '
                        '${record.peakAngularVelocity.toStringAsFixed(1)} rad/s',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppTheme.textSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetailSheet(BuildContext context) {
    final (outcomeFg, outcomeBg, outcomeBorder) = _outcomePalette(
      record.outcome,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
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
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SeverityBadge(
                        severity: record.severity,
                        score: record.severityScore,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: outcomeBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: outcomeBorder),
                      ),
                      child: Text(
                        record.outcome.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: outcomeFg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (record.isSimulated)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF93C5FD)),
                        ),
                        child: Text(
                          'Simulado',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: const Color(0xFF1E3A8A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 14),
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
                const SizedBox(height: 10),
                Text(
                  'Evaluación del motor:',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Text(
                    record.reason,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
