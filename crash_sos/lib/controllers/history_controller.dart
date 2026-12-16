import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:flutter/foundation.dart';

class HistoryController extends ChangeNotifier {
  HistoryController({required this._storage});

  final HistoryStorageService _storage;

  List<IncidentRecord> _incidents = const [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;
  bool _clearedDuringLoad = false;
  Future<void> _writeQueue = Future<void>.value();

  List<IncidentRecord> get incidents => List.unmodifiable(_incidents);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _clearedDuringLoad = false;
    _safeNotify();
    try {
      final loaded = await _storage.loadIncidents();
      if (_disposed) return;
      if (!_clearedDuringLoad) {
        final hadInMemory = _incidents.isNotEmpty;
        final merged = _mergeIncidents(_incidents, loaded);
        final needsResave = hadInMemory && merged.length > _incidents.length;
        _incidents = merged;
        if (needsResave) {
          await _enqueueWrite(() => _storage.saveIncidents(_incidents));
        }
      }
    } on AppFailure catch (e) {
      if (!_disposed) {
        _error = e.message;
      }
    } catch (_) {
      if (!_disposed) {
        _error = 'No se pudo cargar el historial de incidentes.';
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> recordIncident(IncidentRecord record) async {
    final updated = [
      record,
      ..._incidents.where((item) => item.id != record.id),
    ].take(AppConfig.maxHistoryItems).toList(growable: false);
    _incidents = updated;
    _error = null;
    _safeNotify();
    try {
      await _enqueueWrite(() => _storage.saveIncidents(_incidents));
    } on AppFailure catch (e) {
      _error = e.message;
      _safeNotify();
    } catch (_) {
      _error = 'No se pudo guardar el incidente en el historial local.';
      _safeNotify();
    }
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
      updated = [
        record,
        ..._incidents,
      ].take(AppConfig.maxHistoryItems).toList(growable: false);
    }
    _incidents = updated;
    _error = null;
    _safeNotify();
    try {
      await _enqueueWrite(() => _storage.saveIncidents(_incidents));
    } on AppFailure catch (e) {
      _error = e.message;
      _safeNotify();
    } catch (_) {
      _error = 'No se pudo actualizar el incidente en el historial local.';
      _safeNotify();
    }
  }

  Future<void> clearAll() async {
    _clearedDuringLoad = true;
    _incidents = const [];
    _error = null;
    _safeNotify();
    try {
      await _enqueueWrite(() => _storage.clearIncidents());
    } on AppFailure catch (e) {
      _error = e.message;
      _safeNotify();
    } catch (_) {
      _error = 'No se pudo limpiar el historial local.';
      _safeNotify();
    }
  }

  List<IncidentRecord> _mergeIncidents(
    List<IncidentRecord> inMemory,
    List<IncidentRecord> loaded,
  ) {
    if (inMemory.isEmpty) {
      return loaded.take(AppConfig.maxHistoryItems).toList(growable: false);
    }
    final seenIds = <String>{};
    final merged = <IncidentRecord>[];
    for (final item in inMemory) {
      if (seenIds.add(item.id)) {
        merged.add(item);
      }
    }
    for (final item in loaded) {
      if (seenIds.add(item.id)) {
        merged.add(item);
      }
    }
    return merged.take(AppConfig.maxHistoryItems).toList(growable: false);
  }

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final next = _writeQueue.catchError((Object _) {}).then((_) => action());
    _writeQueue = next.catchError((Object _) {});
    return next;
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
