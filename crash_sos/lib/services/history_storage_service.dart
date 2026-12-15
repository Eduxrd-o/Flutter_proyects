import 'dart:convert';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class HistoryStorageService {
  Future<List<IncidentRecord>> loadIncidents();
  Future<void> saveIncidents(List<IncidentRecord> incidents);
  Future<void> clearIncidents();
}

/// Almacena el historial de incidentes (incluyendo coordenadas GPS y direcciones)
/// cifrado mediante el almacenamiento seguro del sistema operativo.
class SecureHistoryStorage implements HistoryStorageService {
  SecureHistoryStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
              ),
            );

  static const String _historyKey = 'crash_sos_incident_history_secure_v1';

  final FlutterSecureStorage _storage;

  @override
  Future<List<IncidentRecord>> loadIncidents() async {
    try {
      final raw = await _storage.read(key: _historyKey);
      if (raw == null || raw.trim().isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const StorageFailure(
          'El historial cifrado tiene un formato inválido.',
        );
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(IncidentRecord.fromJson)
          .toList(growable: false);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const StorageFailure(
        'No se pudo leer el historial cifrado del dispositivo.',
      );
    }
  }

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    try {
      final trimmed = incidents.take(AppConfig.maxHistoryItems).toList();
      final encoded = jsonEncode(trimmed.map((i) => i.toJson()).toList());
      await _storage.write(key: _historyKey, value: encoded);
    } catch (_) {
      throw const StorageFailure(
        'No se pudo guardar el historial en el almacenamiento seguro del dispositivo.',
      );
    }
  }

  @override
  Future<void> clearIncidents() async {
    try {
      await _storage.delete(key: _historyKey);
    } catch (_) {
      throw const StorageFailure(
        'No se pudo limpiar el historial cifrado del dispositivo.',
      );
    }
  }
}

class SharedPrefsHistoryStorage implements HistoryStorageService {
  static const String _historyKey = 'crash_sos_incident_history_v1';

  @override
  Future<List<IncidentRecord>> loadIncidents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.trim().isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(IncidentRecord.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = incidents.take(AppConfig.maxHistoryItems).toList();
    final encoded = jsonEncode(trimmed.map((i) => i.toJson()).toList());
    await prefs.setString(_historyKey, encoded);
  }

  @override
  Future<void> clearIncidents() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }
}
