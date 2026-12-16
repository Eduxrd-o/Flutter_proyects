import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/location_snapshot.dart';

/// Construye el mensaje SOS estructurado para SMS o WhatsApp, adaptándose
/// con elegancia incluso si no hay internet o faltan datos opcionales.
class SosMessageBuilder {
  const SosMessageBuilder._();

  static String build({
    required EmergencyProfile profile,
    CrashAssessment? assessment,
    LocationSnapshot? location,
    HealthFacility? nearestHospital,
    DateTime? timestamp,
  }) {
    final buffer = StringBuffer();
    final name = profile.fullName.trim().isNotEmpty
        ? profile.fullName.trim()
        : 'Usuario de Crash SOS';

    buffer.writeln('ALERTA SOS - $name necesita ayuda urgente.');

    if (assessment == null || assessment.source == DetectionSource.manual) {
      buffer.writeln('Evento: Alerta SOS activada manualmente.');
    } else {
      final modeTag = assessment.isSimulated ? ' [PRUEBA SIMULADA]' : '';
      buffer.writeln(
        'Evento: ${assessment.severity.label.toUpperCase()} '
        '(${assessment.severityScore}/100, pico ${assessment.peakGForce.toStringAsFixed(1)} G)$modeTag.',
      );
    }

    final eventTime = timestamp ?? assessment?.timestamp;
    if (eventTime != null) {
      buffer.writeln('Fecha/Hora: ${_formatTimestamp(eventTime)}');
    }

    if (location != null &&
        GeoUtils.isValidCoordinate(location.latitude, location.longitude)) {
      if (location.address != null && location.address!.trim().isNotEmpty) {
        buffer.writeln('Dirección aprox.: ${location.address!.trim()}');
      }
      final accuracySuffix =
          location.accuracyMeters != null &&
              location.accuracyMeters!.isFinite &&
              location.accuracyMeters! >= 0
          ? ' (±${location.accuracyMeters!.round()} m)'
          : '';
      final cachedSuffix = location.isCached
          ? ' (última ubicación en caché)'
          : '';
      buffer.writeln(
        'Coordenadas: ${location.coordinatesText}$accuracySuffix$cachedSuffix',
      );
      buffer.writeln(
        'Mapa: ${GeoUtils.googleMapsUrl(location.latitude, location.longitude)}',
      );
    } else {
      buffer.writeln('Ubicación GPS: No disponible al momento del envío.');
    }

    if (nearestHospital != null) {
      buffer.writeln(
        'Centro médico cercano: ${nearestHospital.name} '
        '(${GeoUtils.formatDistance(nearestHospital.distanceKm)}).',
      );
    }

    final medicalDetails = <String>[];
    if (profile.bloodType.isNotEmpty &&
        profile.bloodType != 'No especificado') {
      medicalDetails.add('Sangre: ${profile.bloodType}');
    }
    if (profile.allergies.trim().isNotEmpty) {
      medicalDetails.add('Alergias: ${profile.allergies.trim()}');
    }
    if (profile.medicalNotes.trim().isNotEmpty) {
      medicalDetails.add('Notas: ${profile.medicalNotes.trim()}');
    }
    if (medicalDetails.isNotEmpty) {
      buffer.writeln('Datos médicos: ${medicalDetails.join(' | ')}.');
    }

    return buffer.toString().trim();
  }

  static String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
