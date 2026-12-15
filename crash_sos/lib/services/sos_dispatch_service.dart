import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:url_launcher/url_launcher.dart';

abstract class SosDispatchService {
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  });

  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  });

  Future<void> placeCall(String phoneNumber);

  Future<void> openDirections({
    required double latitude,
    required double longitude,
  });
}

class UrlLauncherSosDispatchService implements SosDispatchService {
  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    final cleaned = Validators.normalizePhone(phoneNumber);
    final uri = Uri(
      scheme: 'sms',
      path: cleaned,
      queryParameters: <String, String>{'body': message},
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw const DispatchFailure(
        'No se pudo abrir la aplicación de mensajes SMS en este dispositivo.',
      );
    }
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    final digits = Validators.normalizePhone(phoneNumber).replaceAll('+', '');
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw const DispatchFailure(
        'No se pudo abrir WhatsApp. Puedes usar el botón de SMS o llamada.',
      );
    }
  }

  @override
  Future<void> placeCall(String phoneNumber) async {
    final cleaned = Validators.normalizePhone(phoneNumber);
    final uri = Uri(scheme: 'tel', path: cleaned);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw const DispatchFailure(
        'No se pudo abrir el marcador telefónico en este dispositivo.',
      );
    }
  }

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw const DispatchFailure(
        'No se pudo abrir Google Maps para trazar la ruta.',
      );
    }
  }
}
