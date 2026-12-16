import 'dart:async';

import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/crash_assessment.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryHistoryStorage implements HistoryStorageService {
  _InMemoryHistoryStorage({this.clearFailure, this.loadHandler});

  final Object? clearFailure;
  final Future<List<IncidentRecord>> Function()? loadHandler;
  List<IncidentRecord> stored = const [];
  int clearCalls = 0;

  @override
  Future<List<IncidentRecord>> loadIncidents() =>
      loadHandler?.call() ?? Future.value(stored);

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    stored = List<IncidentRecord>.from(incidents);
  }

  @override
  Future<void> clearIncidents() async {
    clearCalls++;
    if (clearFailure != null) {
      throw clearFailure!;
    }
    stored = const [];
  }
}

class _RawFlutterSecureStorage extends FlutterSecureStorage {
  _RawFlutterSecureStorage([Map<String, String>? initial]) : super() {
    if (initial != null) {
      store.addAll(initial);
    }
  }

  final Map<String, String> store = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      store[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      store.remove(key);
    } else {
      store[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    store.remove(key);
  }
}

IncidentRecord _incident(int index) {
  return IncidentRecord(
    id: 'inc-$index',
    timestamp: DateTime(2026, 12, 16, 10, 0).add(Duration(minutes: index)),
    severity: CrashSeverity.critical,
    severityScore: 85,
    peakGForce: 4.8,
    peakAngularVelocity: 3.4,
    outcome: IncidentOutcome.dispatched,
    reason: 'Evento #$index',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HistoryController capacity & clearAll flows', () {
    test(
      'enforces AppConfig.maxHistoryItems (50) cap keeping the newest incidents',
      () async {
        final storage = _InMemoryHistoryStorage();
        final controller = HistoryController(storage: storage);
        addTearDown(controller.dispose);

        for (int i = 1; i <= AppConfig.maxHistoryItems + 8; i++) {
          await controller.recordIncident(_incident(i));
        }

        expect(controller.incidents, hasLength(AppConfig.maxHistoryItems));
        expect(storage.stored, hasLength(AppConfig.maxHistoryItems));
        // LIFO: el más reciente queda primero y los 8 más antiguos se descartan.
        expect(controller.incidents.first.id, 'inc-58');
        expect(controller.incidents.last.id, 'inc-9');
        expect(
          controller.incidents.any((item) => item.id == 'inc-1'),
          isFalse,
        );
      },
    );

    test('clearAll clears incidents and persisted storage on success', () async {
      final storage = _InMemoryHistoryStorage();
      final controller = HistoryController(storage: storage);
      addTearDown(controller.dispose);

      await controller.recordIncident(_incident(1));
      await controller.recordIncident(_incident(2));
      expect(controller.incidents, hasLength(2));
      expect(storage.stored, hasLength(2));

      await controller.clearAll();

      expect(controller.incidents, isEmpty);
      expect(storage.stored, isEmpty);
      expect(storage.clearCalls, 1);
      expect(controller.error, isNull);
    });

    test('clearAll during in-flight load prevents stale disk items from reappearing', () async {
      final loadCompleter = Completer<List<IncidentRecord>>();
      final storage = _InMemoryHistoryStorage(
        loadHandler: () => loadCompleter.future,
      );
      final controller = HistoryController(storage: storage);
      addTearDown(controller.dispose);

      final loadFuture = controller.load();
      await controller.clearAll();

      loadCompleter.complete([_incident(1), _incident(2)]);
      await loadFuture;

      expect(controller.incidents, isEmpty);
      expect(controller.error, isNull);
    });

    test('clearAll exposes error when storage throws StorageFailure', () async {
      final storage = _InMemoryHistoryStorage(
        clearFailure: const StorageFailure('Error limpiando historial.'),
      );
      final controller = HistoryController(storage: storage);
      addTearDown(controller.dispose);

      await controller.recordIncident(_incident(1));
      await controller.clearAll();

      expect(controller.incidents, isEmpty);
      expect(controller.error, 'Error limpiando historial.');
    });
  });

  group('HistoryStorageService defensive recovery on corrupt JSON', () {
    test(
      'SharedPrefsHistoryStorage returns empty list on malformed or non-list JSON and supports round-trip',
      () async {
        SharedPreferences.setMockInitialValues({
          'crash_sos_incident_history_v1': '{corrupt-json[',
        });
        final storage = SharedPrefsHistoryStorage();
        expect(await storage.loadIncidents(), isEmpty);

        SharedPreferences.setMockInitialValues({
          'crash_sos_incident_history_v1': '{"not":"a-list"}',
        });
        expect(await storage.loadIncidents(), isEmpty);

        await storage.saveIncidents([_incident(1), _incident(2)]);
        final loaded = await storage.loadIncidents();
        expect(loaded.map((e) => e.id).toList(), ['inc-1', 'inc-2']);

        await storage.clearIncidents();
        expect(await storage.loadIncidents(), isEmpty);
      },
    );

    test(
      'SecureHistoryStorage converts corrupt or non-list JSON into StorageFailure and HistoryController surfaces it cleanly',
      () async {
        const secureKey = 'crash_sos_incident_history_secure_v1';

        final malformedFake = _RawFlutterSecureStorage({
          secureKey: '{not-valid-json',
        });
        final malformedStorage = SecureHistoryStorage(storage: malformedFake);
        await expectLater(
          malformedStorage.loadIncidents(),
          throwsA(isA<StorageFailure>()),
        );

        final nonListFake = _RawFlutterSecureStorage({
          secureKey: '{"unexpected": 123}',
        });
        final nonListStorage = SecureHistoryStorage(storage: nonListFake);
        await expectLater(
          nonListStorage.loadIncidents(),
          throwsA(
            isA<StorageFailure>().having(
              (e) => e.message,
              'message',
              contains('formato inválido'),
            ),
          ),
        );

        final controller = HistoryController(storage: nonListStorage);
        addTearDown(controller.dispose);
        await controller.load();
        expect(controller.incidents, isEmpty);
        expect(controller.error, contains('formato inválido'));
      },
    );
  });
}
