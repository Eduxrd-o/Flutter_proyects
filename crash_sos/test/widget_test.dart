import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/main.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/incident_record.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:crash_sos/services/alert_feedback_service.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:crash_sos/services/sensor_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSensorService implements SensorService {
  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() => const Stream.empty();
}

class _FakeLocationService implements LocationService {
  _FakeLocationService({this.failureToThrow});

  final AppFailure? failureToThrow;

  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    if (failureToThrow != null) throw failureToThrow!;
    return LocationSnapshot(
      latitude: 4.610,
      longitude: -74.081,
      timestamp: DateTime(2026, 12, 14),
    );
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class _FakeGeocodingService implements GeocodingApiService {
  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    return 'Carrera 10 # 20-30, Bogotá';
  }
}

class _FakeHealthApiService implements NearbyHealthApiService {
  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async {
    return const [
      HealthFacility(
        id: '1',
        name: 'Hospital Universitario Central',
        type: HealthFacilityType.hospital,
        latitude: 4.612,
        longitude: -74.082,
        distanceKm: 0.35,
        isEmergency24h: true,
      ),
    ];
  }
}

class _InMemorySecureStorage implements SecureStorageService {
  EmergencyProfile _profile = const EmergencyProfile();

  @override
  Future<EmergencyProfile> loadProfile() async => _profile;

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    _profile = profile;
  }
}

class _InMemoryHistoryStorage implements HistoryStorageService {
  List<IncidentRecord> _items = const [];

  @override
  Future<void> clearIncidents() async => _items = const [];

  @override
  Future<List<IncidentRecord>> loadIncidents() async => _items;

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    _items = incidents;
  }
}

class _FakeDispatchService implements SosDispatchService {
  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {}

  @override
  Future<void> placeCall(String phoneNumber) async {}

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {}

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {}
}

class _SpyAlertFeedbackService implements AlertFeedbackService {
  int pulseCount = 0;
  int stopCount = 0;
  final List<bool> keepScreenOnCalls = [];

  @override
  Future<void> triggerCountdownPulse() async {
    pulseCount++;
  }

  @override
  Future<void> stopAlertFeedback() async {
    stopCount++;
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    keepScreenOnCalls.add(enabled);
  }
}

void main() {
  Widget buildTestApp({
    AppFailure? locationFailure,
    AlertFeedbackService? alertFeedbackService,
  }) {
    return CrashSosApp(
      sensorService: _FakeSensorService(),
      locationService: _FakeLocationService(failureToThrow: locationFailure),
      geocodingService: _FakeGeocodingService(),
      healthApiService: _FakeHealthApiService(),
      secureStorageService: _InMemorySecureStorage(),
      historyStorageService: _InMemoryHistoryStorage(),
      dispatchService: _FakeDispatchService(),
      alertFeedbackService:
          alertFeedbackService ?? const NoOpAlertFeedbackService(),
    );
  }

  testWidgets('simulating critical impact opens SOS countdown and cancelling logs incident', (tester) async {
    final feedbackSpy = _SpyAlertFeedbackService();
    await tester.pumpWidget(buildTestApp(alertFeedbackService: feedbackSpy));
    await tester.pumpAndSettle();

    // Desplaza la vista principal para dejar visible el panel de simulador.
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();

    final simTile = find.text('Simulador de Pruebas (Laboratorio)');
    await tester.ensureVisible(simTile);
    await tester.tap(simTile);
    await tester.pumpAndSettle();

    // Dispara impacto crítico simulado asegurando visibilidad fuera de la barra inferior.
    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
    await tester.pumpAndSettle();
    final criticalBtn = find.text('Simular impacto crítico (dispara SOS)');
    await tester.ensureVisible(criticalBtn);
    await tester.tap(criticalBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Debe abrir la pantalla de cuenta regresiva SOS en modo simulacro seguro
    // y activar alarma/pantalla encendida.
    expect(find.text('ALERTA CRASH SOS'), findsOneWidget);
    expect(find.text('MODO SIMULACRO SEGURO'), findsOneWidget);
    expect(find.text('ESTOY BIEN — CANCELAR ALERTA'), findsOneWidget);
    expect(feedbackSpy.pulseCount, greaterThanOrEqualTo(1));
    expect(feedbackSpy.keepScreenOnCalls, contains(true));

    // Cancela la alerta.
    await tester.tap(find.text('ESTOY BIEN — CANCELAR ALERTA'));
    await tester.pumpAndSettle();
    expect(feedbackSpy.stopCount, greaterThanOrEqualTo(1));
    expect(feedbackSpy.keepScreenOnCalls.last, isFalse);

    // Navega a Historial y verifica que se registró como cancelada.
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelada por usuario'), findsOneWidget);
  });

  testWidgets('hospitals tab shows permission error feedback when GPS permission is denied', (tester) async {
    await tester.pumpWidget(
      buildTestApp(locationFailure: const PermissionDeniedFailure()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hospitales'));
    await tester.pumpAndSettle();

    expect(find.text('Permiso de ubicación necesario'), findsOneWidget);
    expect(find.text('Conceder permiso'), findsOneWidget);
  });

  testWidgets('hospitals tab loads and displays nearby facility with resolved address', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hospitales'));
    await tester.pumpAndSettle();

    expect(find.text('Hospital Universitario Central'), findsOneWidget);
    expect(find.text('Carrera 10 # 20-30, Bogotá'), findsOneWidget);
  });

  testWidgets('profile tab rejects invalid phone number and saves valid contact', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    // Intenta guardar con teléfono inválido.
    final dialogFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(dialogFields.at(0), 'Laura Mendoza');
    await tester.enterText(dialogFields.at(1), 'Hermana');
    await tester.enterText(dialogFields.at(2), '123');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Ingresa un teléfono válido'),
      findsOneWidget,
    );

    // Corrige con teléfono válido y guarda.
    await tester.enterText(dialogFields.at(2), '+573001112233');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Laura Mendoza'), findsOneWidget);
    // Verifica enmascaramiento de PII en pantalla.
    expect(find.textContaining('2233'), findsOneWidget);
    expect(find.textContaining('+573001112233'), findsNothing);
  });
}
