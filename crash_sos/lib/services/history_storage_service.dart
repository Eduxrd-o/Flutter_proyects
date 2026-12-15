import 'dart:convert';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class HistoryStorageService {
  Future<List<IncidentRecord>> loadIncidents();
  Future<void> saveIncidents(List<IncidentRecord> incidents);
  Future<void> clearIncidents();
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
