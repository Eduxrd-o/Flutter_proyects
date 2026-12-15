import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/models/crash_assessment.dart';

/// Resultado de evaluación de seguridad antes de invocar un canal externo SOS.
class DispatchGuardDecision {
  const DispatchGuardDecision({
    required this.allowExternalDispatch,
    required this.isDryRun,
    required this.isEmergencyNumber,
    required this.channel,
    required this.message,
  });

  final bool allowExternalDispatch;
  final bool isDryRun;
  final bool isEmergencyNumber;
  final String channel;
  final String message;
}

/// Guardrail de dominio para evitar despachos reales o llamadas accidentales
/// a líneas de emergencia (911/112/123/999) durante simulaciones o canales no asistidos.
class EmergencyDispatchGuard {
  const EmergencyDispatchGuard();

  static const String channelSms = 'sms';
  static const String channelWhatsApp = 'whatsapp';
  static const String channelCall = 'call';

  static const Set<String> emergencyNumbers = {
    '911',
    '112',
    '123',
    '999',
  };

  static bool isEmergencyNumber(String phone) {
    final digits = Validators.normalizePhone(phone).replaceAll('+', '');
    return emergencyNumbers.contains(digits);
  }

  DispatchGuardDecision evaluate({
    required String targetPhone,
    required DetectionSource source,
    required String channel,
  }) {
    final normalizedChannel = channel.trim().toLowerCase();
    final emergencyTarget = isEmergencyNumber(targetPhone);
    final cleanedPhone = Validators.normalizePhone(targetPhone);
    final channelLabel = _channelLabel(normalizedChannel);

    // Regla 1: En modo simulación NUNCA se permite despacho externo real.
    if (source == DetectionSource.simulated) {
      final message = emergencyTarget
          ? 'Simulacro seguro completado: se bloqueó el intento de $channelLabel al $cleanedPhone. No se realizó ninguna llamada ni SMS real.'
          : 'Simulacro seguro completado ($channelLabel): no se realizó ninguna llamada ni SMS real.';
      return DispatchGuardDecision(
        allowExternalDispatch: false,
        isDryRun: true,
        isEmergencyNumber: emergencyTarget,
        channel: normalizedChannel,
        message: message,
      );
    }

    // Regla 2: En alerta real dirigida a un número de emergencias, solo se permite
    // marcación asistida (ACTION_DIAL), nunca SMS/WhatsApp automático sin aviso.
    if (emergencyTarget) {
      if (normalizedChannel == channelCall) {
        return DispatchGuardDecision(
          allowExternalDispatch: true,
          isDryRun: false,
          isEmergencyNumber: true,
          channel: normalizedChannel,
          message:
              'Abriendo marcador asistido (ACTION_DIAL) para $cleanedPhone. Confirma manualmente para llamar.',
        );
      }
      return DispatchGuardDecision(
        allowExternalDispatch: false,
        isDryRun: false,
        isEmergencyNumber: true,
        channel: normalizedChannel,
        message:
            'No se permite enviar $channelLabel al número de emergencias $cleanedPhone. Usa la llamada asistida (ACTION_DIAL) o configura un contacto personal.',
      );
    }

    // Regla 3: Contacto personal en alerta real (automática o manual).
    return DispatchGuardDecision(
      allowExternalDispatch: true,
      isDryRun: false,
      isEmergencyNumber: false,
      channel: normalizedChannel,
      message: _personalAllowedMessage(normalizedChannel),
    );
  }

  static String _channelLabel(String channel) {
    switch (channel) {
      case channelSms:
        return 'SMS';
      case channelWhatsApp:
        return 'WhatsApp';
      case channelCall:
        return 'llamada';
      default:
        return channel;
    }
  }

  static String _personalAllowedMessage(String channel) {
    switch (channel) {
      case channelSms:
        return 'SMS preparado para el contacto de emergencia.';
      case channelWhatsApp:
        return 'Mensaje de WhatsApp preparado para el contacto de emergencia.';
      case channelCall:
        return 'Abriendo marcador telefónico para el contacto de emergencia.';
      default:
        return 'Despacho autorizado para el contacto de emergencia.';
    }
  }
}
