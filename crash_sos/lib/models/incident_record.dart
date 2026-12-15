import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/models/crash_assessment.dart';

enum IncidentOutcome {
  dispatched('Alerta enviada'),
  cancelledByUser('Cancelada por usuario'),
  warningLogged('Advertencia registrada'),
  falsePositiveFiltered('Falso positivo filtrado');

  const IncidentOutcome(this.label);

  final String label;

  static IncidentOutcome fromName(String? name) {
    return IncidentOutcome.values.firstWhere(
      (o) => o.name == name,
      orElse: () => IncidentOutcome.warningLogged,
    );
  }
}

class IncidentRecord {
  const IncidentRecord({
    required this.id,
    required this.timestamp,
    required this.severity,
    required this.severityScore,
    required this.peakGForce,
    required this.peakAngularVelocity,
    required this.outcome,
    required this.reason,
    this.latitude,
    this.longitude,
    this.address,
    this.nearestHospitalName,
    bool isSimulated = false,
    DetectionSource? source,
  })  : source = source ??
            (isSimulated
                ? DetectionSource.simulated
                : DetectionSource.automatic),
        isSimulated = isSimulated || source == DetectionSource.simulated;

  final String id;
  final DateTime timestamp;
  final CrashSeverity severity;
  final int severityScore;
  final double peakGForce;
  final double peakAngularVelocity;
  final IncidentOutcome outcome;
  final String reason;
  final double? latitude;
  final double? longitude;
  final String? address;
  final String? nearestHospitalName;
  final bool isSimulated;
  final DetectionSource source;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      GeoUtils.isValidCoordinate(latitude!, longitude!);

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'severity': severity.name,
        'severityScore': severityScore,
        'peakGForce': peakGForce,
        'peakAngularVelocity': peakAngularVelocity,
        'outcome': outcome.name,
        'reason': reason,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        'nearestHospitalName': nearestHospitalName,
        'isSimulated': isSimulated,
        'source': source.name,
      };

  factory IncidentRecord.fromJson(Map<Object?, Object?> rawJson) {
    final json = Map<String, dynamic>.from(rawJson);
    final rawScore = (json['severityScore'] as num?)?.toInt() ?? 0;
    final isSimulated = (json['isSimulated'] as bool?) ?? false;
    final parsedSource = DetectionSource.tryFromName(json['source'] as String?);
    return IncidentRecord(
      id: (json['id'] as String?) ?? '',
      timestamp: DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
      severity: CrashSeverity.fromName(json['severity'] as String?),
      severityScore: rawScore.clamp(0, 100),
      peakGForce: (json['peakGForce'] as num?)?.toDouble() ?? 0.0,
      peakAngularVelocity:
          (json['peakAngularVelocity'] as num?)?.toDouble() ?? 0.0,
      outcome: IncidentOutcome.fromName(json['outcome'] as String?),
      reason: (json['reason'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      address: json['address'] as String?,
      nearestHospitalName: json['nearestHospitalName'] as String?,
      isSimulated: isSimulated,
      source: parsedSource,
    );
  }
}
