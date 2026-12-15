import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

typedef UrlLauncherFn = Future<bool> Function(
  Uri url, {
  LaunchMode mode,
});

final RegExp _multiPhoneSeparator = RegExp(r'[;,/|]');
const int _minPhoneDigits = 3;

/// Extrae y normaliza el primer número telefónico válido de una cadena cruda.
///
/// Soporta múltiples números frecuentes en OpenStreetMap separados por `;`,
/// `,`, `/` o `|`. Permite números cortos de emergencia (mínimo 3 dígitos,
/// como `911`) y lanza [DispatchFailure] si no hay dígitos suficientes.
String extractPrimaryPhone(String rawPhone) {
  final trimmed = rawPhone.trim();
  if (trimmed.isEmpty) {
    throw const DispatchFailure(
      'No se proporcionó un número telefónico válido.',
    );
  }

  for (final segment in trimmed.split(_multiPhoneSeparator)) {
    final candidate = segment.trim();
    if (candidate.isEmpty) continue;

    final normalized = Validators.normalizePhone(candidate);
    final digitsOnly = normalized.replaceAll('+', '');
    if (digitsOnly.length >= _minPhoneDigits) {
      return normalized;
    }
  }

  throw const DispatchFailure(
    'El número telefónico no contiene dígitos válidos suficientes para realizar la acción.',
  );
}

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
  UrlLauncherSosDispatchService({UrlLauncherFn? launcher})
      : _launcher = launcher ?? _defaultLauncher;

  final UrlLauncherFn _launcher;

  static Future<bool> _defaultLauncher(
    Uri url, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) {
    return launchUrl(url, mode: mode);
  }

  Future<void> _launchExternal(
    Uri uri, {
    required String failureMessage,
  }) async {
    try {
      final launched = await _launcher(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw DispatchFailure(failureMessage);
      }
    } on DispatchFailure {
      rethrow;
    } on PlatformException {
      throw DispatchFailure(
        '$failureMessage Verifica que exista una aplicación compatible instalada.',
      );
    } on ArgumentError {
      throw DispatchFailure(
        '$failureMessage El enlace generado no es válido.',
      );
    } catch (_) {
      throw DispatchFailure(failureMessage);
    }
  }

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    final cleaned = extractPrimaryPhone(phoneNumber);
    final uri = Uri(
      scheme: 'sms',
      path: cleaned,
      query: 'body=${Uri.encodeComponent(message)}',
    );
    await _launchExternal(
      uri,
      failureMessage:
          'No se pudo abrir la aplicación de mensajes SMS en este dispositivo.',
    );
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    final digits = extractPrimaryPhone(phoneNumber).replaceAll('+', '');
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
    );
    await _launchExternal(
      uri,
      failureMessage:
          'No se pudo abrir WhatsApp. Puedes usar el botón de SMS o llamada.',
    );
  }

  @override
  Future<void> placeCall(String phoneNumber) async {
    final cleaned = extractPrimaryPhone(phoneNumber);
    final uri = Uri(scheme: 'tel', path: cleaned);
    await _launchExternal(
      uri,
      failureMessage:
          'No se pudo abrir el marcador telefónico en este dispositivo.',
    );
  }

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {
    if (!GeoUtils.isValidCoordinate(latitude, longitude)) {
      throw const DispatchFailure(
        'Las coordenadas de destino no son válidas para trazar la ruta.',
      );
    }

    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}',
    );
    await _launchExternal(
      uri,
      failureMessage: 'No se pudo abrir Google Maps para trazar la ruta.',
    );
  }
}
