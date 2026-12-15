import 'dart:convert';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class SecureStorageService {
  Future<EmergencyProfile> loadProfile();
  Future<void> saveProfile(EmergencyProfile profile);
}

/// Protege datos personales y médicos (nombre, sangre, alergias y contactos SOS)
/// mediante cifrado del sistema operativo (Android Keystore / EncryptedSharedPreferences).
class FlutterSecureProfileStorage implements SecureStorageService {
  FlutterSecureProfileStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
              ),
            );

  static const String _profileKey = 'crash_sos_emergency_profile_v1';

  final FlutterSecureStorage _storage;

  @override
  Future<EmergencyProfile> loadProfile() async {
    try {
      final raw = await _storage.read(key: _profileKey);
      if (raw == null || raw.trim().isEmpty) {
        return const EmergencyProfile();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const StorageFailure(
          'Los datos del perfil seguro están dañados. Vuelve a guardar tu ficha médica.',
        );
      }
      return EmergencyProfile.fromJson(decoded);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const StorageFailure(
        'No se pudo leer el perfil cifrado desde el almacenamiento seguro del dispositivo (Keystore).',
      );
    }
  }

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    try {
      final encoded = jsonEncode(profile.toJson());
      await _storage.write(key: _profileKey, value: encoded);
    } catch (_) {
      throw const StorageFailure(
        'No se pudo guardar el perfil en el almacenamiento seguro del dispositivo.',
      );
    }
  }
}
