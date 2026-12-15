import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:material_ui/material_ui.dart';

class SeverityBadge extends StatelessWidget {
  const SeverityBadge({
    super.key,
    required this.severity,
    this.score,
  });

  final CrashSeverity severity;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (severity) {
      CrashSeverity.critical => (
          AppTheme.emergencyRed.withValues(alpha: 0.14),
          AppTheme.emergencyRed,
          Icons.warning_rounded,
        ),
      CrashSeverity.moderate => (
          AppTheme.warningAmber.withValues(alpha: 0.16),
          AppTheme.warningAmber,
          Icons.report_problem_outlined,
        ),
      CrashSeverity.low => (
          AppTheme.safeGreen.withValues(alpha: 0.14),
          AppTheme.safeGreen,
          Icons.check_circle_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 4),
          Text(
            score != null ? '${severity.label} ($score)' : severity.label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
