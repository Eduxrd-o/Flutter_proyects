import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:flutter/foundation.dart';

class HistoryController extends ChangeNotifier {
  HistoryController({required this._storage});

  final HistoryStorageService _storage;

  List<IncidentRecord> _incidents = const [];
  bool _isLoading = false;
  bool _disposed = false;

  List<IncidentRecord> get incidents => List.unmodifiable(_incidents);
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    _safeNotify();
    try {
      _incidents = await _storage.loadIncidents();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> recordIncident(IncidentRecord record) async {
    final updated = [record, ..._incidents]
        .take(AppConfig.maxHistoryItems)
        .toList(growable: false);
    _incidents = updated;
    _safeNotify();
    await _storage.saveIncidents(updated);
  }

  Future<void> upsertIncident(IncidentRecord record) async {
    final index = _incidents.indexWhere((item) => item.id == record.id);
    final List<IncidentRecord> updated;
    if (index >= 0) {
      updated = [
        for (int i = 0; i < _incidents.length; i++)
          if (i == index) record else _incidents[i],
      ];
    } else {
      updated = [record, ..._incidents]
          .take(AppConfig.maxHistoryItems)
          .toList(growable: false);
    }
    _incidents = updated;
    _safeNotify();
    await _storage.saveIncidents(updated);
  }

  Future<void> clearAll() async {
    _incidents = const [];
    _safeNotify();
    await _storage.clearIncidents();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
