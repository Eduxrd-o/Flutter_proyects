import 'package:crash_sos/models/crash_assessment.dart';
import 'package:material_ui/material_ui.dart';

class SeverityBadge extends StatelessWidget {
  const SeverityBadge({super.key, required this.severity, this.score});

  final CrashSeverity severity;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final (
      Color bg,
      Color fg,
      Color border,
      IconData icon,
    ) = switch (severity) {
      CrashSeverity.critical => (
        const Color(0xFFFEE2E2),
        const Color(0xFFB91C1C),
        const Color(0xFFFCA5A5),
        Icons.warning_rounded,
      ),
      CrashSeverity.moderate => (
        const Color(0xFFFFEDD5),
        const Color(0xFF9A3412),
        const Color(0xFFFDBA74),
        Icons.report_problem_outlined,
      ),
      CrashSeverity.low => (
        const Color(0xFFDCFCE7),
        const Color(0xFF166534),
        const Color(0xFF86EFAC),
        Icons.check_circle_outline,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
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
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}
