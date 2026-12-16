import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/main.dart';
import 'package:crash_sos/models/crash_assessment.dart';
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
import 'package:crash_sos/ui/screens/history_screen.dart';
import 'package:crash_sos/ui/screens/monitor_screen.dart';
import 'package:crash_sos/ui/screens/profile_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _ConfigurableSensorService implements SensorService {
  _ConfigurableSensorService({this.errorOnWatch});

  final Object? errorOnWatch;

  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() {
    if (errorOnWatch != null) {
      return Stream<SensorSample>.error(errorOnWatch!);
    }
    return const Stream<SensorSample>.empty();
  }
}

class _StreamSensorService implements SensorService {
  _StreamSensorService(this._stream);

  final Stream<SensorSample> _stream;

  @override
  bool get gyroscopeAvailable => true;

  @override
  ValueListenable<bool>? get gyroscopeAvailability => null;

  @override
  Stream<SensorSample> watchSensors() => _stream;
}

class _ConfigurableLocationService implements LocationService {
  _ConfigurableLocationService({
    this.failureToThrow,
    LocationSnapshot? location,
  }) : _location =
           location ??
           LocationSnapshot(
             latitude: 4.610,
             longitude: -74.081,
             timestamp: DateTime(2026, 12, 16, 10, 0),
           );

  AppFailure? failureToThrow;
  final LocationSnapshot _location;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;

  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    if (failureToThrow != null) throw failureToThrow!;
    return _location;
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openLocationSettingsCalls++;
    return true;
  }
}

class _ConfigurableGeocodingService implements GeocodingApiService {
  _ConfigurableGeocodingService({this.failureToThrow});

  AppFailure? failureToThrow;

  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    if (failureToThrow != null) throw failureToThrow!;
    return 'Carrera 10 # 20-30, Bogotá';
  }
}

class _ConfigurableHealthApiService implements NearbyHealthApiService {
  _ConfigurableHealthApiService({
    this.facilities = const [
      HealthFacility(
        id: 'h1',
        name: 'Hospital Universitario Central',
        type: HealthFacilityType.hospital,
        latitude: 4.612,
        longitude: -74.082,
        distanceKm: 0.35,
        address: 'Av. Caracas # 18-40',
        phone: '+576013456789',
        isEmergency24h: true,
      ),
    ],
    this.failureToThrow,
  });

  List<HealthFacility> facilities;
  AppFailure? failureToThrow;

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async {
    if (failureToThrow != null) throw failureToThrow!;
    return facilities;
  }
}

class _InMemorySecureStorage implements SecureStorageService {
  _InMemorySecureStorage({EmergencyProfile? initialProfile})
    : _profile = initialProfile ?? const EmergencyProfile();

  EmergencyProfile _profile;

  EmergencyProfile get currentProfile => _profile;

  @override
  Future<EmergencyProfile> loadProfile() async => _profile;

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    _profile = profile;
  }
}

class _InMemoryHistoryStorage implements HistoryStorageService {
  _InMemoryHistoryStorage({List<IncidentRecord>? initialItems})
    : _items = List<IncidentRecord>.from(initialItems ?? const []);

  List<IncidentRecord> _items;

  @override
  Future<void> clearIncidents() async => _items = const [];

  @override
  Future<List<IncidentRecord>> loadIncidents() async => _items;

  @override
  Future<void> saveIncidents(List<IncidentRecord> incidents) async {
    _items = List<IncidentRecord>.from(incidents);
  }
}

class _SpyDispatchService implements SosDispatchService {
  final List<String> placedCalls = [];
  final List<(String, String)> sentSms = [];
  final List<(String, String)> sentWhatsApp = [];
  final List<(double, double)> openedDirections = [];

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {
    openedDirections.add((latitude, longitude));
  }

  @override
  Future<void> placeCall(String phoneNumber) async {
    placedCalls.add(phoneNumber);
  }

  @override
  Future<void> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    sentSms.add((phoneNumber, message));
  }

  @override
  Future<void> sendWhatsApp({
    required String phoneNumber,
    required String message,
  }) async {
    sentWhatsApp.add((phoneNumber, message));
  }
}

Widget _buildApp({
  SensorService? sensorService,
  LocationService? locationService,
  GeocodingApiService? geocodingService,
  NearbyHealthApiService? healthApiService,
  SecureStorageService? secureStorageService,
  HistoryStorageService? historyStorageService,
  SosDispatchService? dispatchService,
}) {
  return CrashSosApp(
    sensorService: sensorService ?? _ConfigurableSensorService(),
    locationService: locationService ?? _ConfigurableLocationService(),
    geocodingService: geocodingService ?? _ConfigurableGeocodingService(),
    healthApiService: healthApiService ?? _ConfigurableHealthApiService(),
    secureStorageService: secureStorageService ?? _InMemorySecureStorage(),
    historyStorageService: historyStorageService ?? _InMemoryHistoryStorage(),
    dispatchService: dispatchService ?? _SpyDispatchService(),
    alertFeedbackService: const NoOpAlertFeedbackService(),
  );
}

Future<void> _tapSimulatorButton(WidgetTester tester, String label) async {
  final monitorScrollable = find.descendant(
    of: find.byType(MonitorScreen),
    matching: find.byType(Scrollable),
  );
  final simTile = find.text('Simulador de Pruebas (Laboratorio)');
  await tester.scrollUntilVisible(simTile, 250, scrollable: monitorScrollable);
  await tester.pumpAndSettle();

  final targetBtn = find.text(label);
  if (targetBtn.evaluate().isEmpty) {
    await tester.tap(simTile);
    await tester.pumpAndSettle();
  }

  await tester.scrollUntilVisible(
    targetBtn,
    200,
    scrollable: monitorScrollable,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(targetBtn);
  await tester.pumpAndSettle();
  await tester.tap(targetBtn);
}

void main() {
  group('SOS countdown expiration & anti-911 guardrail in UI', () {
    testWidgets(
      'simulated critical impact reaches 0s, blocks real 911 dispatch and logs dispatched incident',
      (tester) async {
        final dispatchSpy = _SpyDispatchService();
        await tester.pumpWidget(
          _buildApp(
            dispatchService: dispatchSpy,
            secureStorageService: _InMemorySecureStorage(
              initialProfile: const EmergencyProfile(countdownSeconds: 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _tapSimulatorButton(
          tester,
          'Simular impacto crítico (dispara SOS)',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('ALERTA CRASH SOS'), findsOneWidget);
        expect(find.text('MODO SIMULACRO SEGURO'), findsOneWidget);
        expect(find.text('10s'), findsOneWidget);

        // Avanza la cuenta regresiva completa hasta 0 s.
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pumpAndSettle();

        expect(find.text('SOS'), findsWidgets);
        expect(find.text('SIMULACRO SEGURO'), findsOneWidget);
        expect(
          find.textContaining('Simulacro seguro completado'),
          findsOneWidget,
        );
        expect(
          find.textContaining('se bloqueó el intento de llamada al 911'),
          findsOneWidget,
        );
        // Guardrail: ningún canal externo real fue invocado.
        expect(dispatchSpy.placedCalls, isEmpty);
        expect(dispatchSpy.sentSms, isEmpty);
        expect(dispatchSpy.sentWhatsApp, isEmpty);

        // Cierra la pantalla de alerta expirada y verifica el registro en Historial.
        final closeBtn = find.text('Cerrar pantalla de alerta');
        await tester.ensureVisible(closeBtn);
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();

        expect(find.text('ALERTA CRASH SOS'), findsNothing);

        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();

        expect(find.text('Alerta enviada'), findsOneWidget);
        expect(find.text('Simulado'), findsOneWidget);
      },
    );
  });

  group('Moderate impact & false positive flows in UI', () {
    testWidgets(
      'moderate fall shows verification card with SnackBar, supports dismiss and escalation to SOS',
      (tester) async {
        await tester.pumpWidget(_buildApp());
        await tester.pumpAndSettle();

        await _tapSimulatorButton(
          tester,
          'Simular caída moderada (verificación)',
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Impacto moderado detectado — ¿Estás bien?'),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('ALERTA CRASH SOS'), findsNothing);

        // Descarta la advertencia moderada.
        await tester.tap(find.text('Estoy bien'));
        await tester.pumpAndSettle();

        expect(
          find.text('Impacto moderado detectado — ¿Estás bien?'),
          findsNothing,
        );
        expect(
          find.text('Confirmaste que te encuentras bien.'),
          findsOneWidget,
        );

        // Repite simulación moderada y escala a SOS.
        await _tapSimulatorButton(
          tester,
          'Simular caída moderada (verificación)',
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Impacto moderado detectado — ¿Estás bien?'),
          findsOneWidget,
        );

        await tester.tap(find.text('Pedir SOS'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('ALERTA CRASH SOS'), findsOneWidget);
        expect(find.text('MODO SIMULACRO SEGURO'), findsOneWidget);

        // Cancela la alerta para cerrar el timer limpio.
        await tester.tap(find.text('ESTOY BIEN — CANCELAR ALERTA'));
        await tester.pumpAndSettle();
        expect(find.text('ALERTA CRASH SOS'), findsNothing);
      },
    );

    testWidgets(
      'simulated pocket false positive does not open SOS, shows feedback and logs filtered incident',
      (tester) async {
        await tester.pumpWidget(_buildApp());
        await tester.pumpAndSettle();

        await _tapSimulatorButton(
          tester,
          'Simular falso positivo (bolsillo/bache)',
        );
        await tester.pumpAndSettle();

        expect(find.text('ALERTA CRASH SOS'), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);

        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();

        expect(find.text('Falso positivo filtrado'), findsOneWidget);
      },
    );
  });

  group('Network errors and offline mode in UI', () {
    testWidgets(
      'NearbyHospitalsScreen shows NetworkFailure error and loads facilities after Retry',
      (tester) async {
        final healthApi = _ConfigurableHealthApiService(
          failureToThrow: const NetworkFailure(),
        );
        await tester.pumpWidget(_buildApp(healthApiService: healthApi));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(
          find.text('No se pudieron cargar los centros cercanos'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);

        // Restablece el servicio y reintenta desde la UI.
        healthApi.failureToThrow = null;
        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Hospital Universitario Central'), findsOneWidget);
        expect(find.text('Urgencias'), findsOneWidget);
      },
    );

    testWidgets(
      'NearbyHospitalsScreen shows cloud_off busy state on ServiceUnavailableFailure instead of offline',
      (tester) async {
        final healthApi = _ConfigurableHealthApiService(
          failureToThrow: const ServiceUnavailableFailure(),
        );
        await tester.pumpWidget(_buildApp(healthApiService: healthApi));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(
          find.text('Servicio de mapas temporalmente ocupado'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
        expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
      },
    );

    testWidgets(
      'SosCountdownScreen degrades gracefully offline preserving GPS coordinates and ICE Medical Card',
      (tester) async {
        await tester.pumpWidget(
          _buildApp(
            geocodingService: _ConfigurableGeocodingService(
              failureToThrow: const NetworkFailure(),
            ),
            healthApiService: _ConfigurableHealthApiService(
              failureToThrow: const NetworkFailure(),
            ),
            secureStorageService: _InMemorySecureStorage(
              initialProfile: const EmergencyProfile(
                fullName: 'Sofía Martínez',
                bloodType: 'A-',
                allergies: 'Sulfamidas',
                medicalNotes: 'Diabetes tipo 1',
                contacts: [
                  EmergencyContact(
                    id: 'c1',
                    name: 'Andrés Martínez',
                    relationship: 'Hermano',
                    phone: '+573009998877',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('SOS'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('ALERTA CRASH SOS'), findsOneWidget);
        expect(
          find.text(
            'Sin acceso a internet: el SOS incluirá tus coordenadas GPS exactas.',
          ),
          findsOneWidget,
        );
        expect(find.text('GPS: 4.61000, -74.08100'), findsOneWidget);
        expect(find.text('Tarjeta Médica ICE'), findsOneWidget);
        expect(find.text('A-'), findsOneWidget);
        expect(find.textContaining('Sofía Martínez'), findsWidgets);
        expect(find.textContaining('Sulfamidas'), findsOneWidget);

        await tester.tap(find.text('ESTOY BIEN — CANCELAR ALERTA'));
        await tester.pumpAndSettle();
      },
    );
  });

  group('Sensor errors, GPS permissions, empty state and filters in UI', () {
    testWidgets(
      'MonitorScreen displays sensor unavailable state when sensor stream fails',
      (tester) async {
        await tester.pumpWidget(
          _buildApp(
            sensorService: _ConfigurableSensorService(
              errorOnWatch: const SensorUnavailableFailure(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Activar escudo'));
        await tester.pumpAndSettle();

        expect(find.text('Sensores no disponibles'), findsOneWidget);
        expect(
          find.textContaining('sensores de movimiento no están disponibles'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'MonitorScreen activates inertial shield with GPS off and shows single location warning dialog',
      (tester) async {
        final sensorController = StreamController<SensorSample>();
        addTearDown(sensorController.close);
        final location = _ConfigurableLocationService(
          failureToThrow: const LocationDisabledFailure(),
        );

        await tester.pumpWidget(
          _buildApp(
            sensorService: _StreamSensorService(sensorController.stream),
            locationService: location,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Activar escudo'));
        await tester.pumpAndSettle();

        // El escudo inercial queda activo y muestra el popup de aviso GPS una sola vez.
        expect(find.text('Pausar escudo'), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Ubicación desactivada'), findsOneWidget);
        expect(find.text('Continuar solo con sensores'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Activar ubicación'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Continuar solo con sensores'));
        await tester.pumpAndSettle();

        // No debe reabrirse el diálogo en bucle tras descartarlo.
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Pausar escudo'), findsOneWidget);
      },
    );

    testWidgets(
      'NearbyHospitalsScreen handles LocationDisabledFailure and triggers openLocationSettings',
      (tester) async {
        final location = _ConfigurableLocationService(
          failureToThrow: const LocationDisabledFailure(),
        );
        await tester.pumpWidget(_buildApp(locationService: location));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(find.text('GPS desactivado'), findsOneWidget);
        expect(find.text('Activar ubicación'), findsOneWidget);

        await tester.tap(find.text('Activar ubicación'));
        await tester.pumpAndSettle();
        expect(location.openLocationSettingsCalls, 1);
      },
    );

    testWidgets(
      'NearbyHospitalsScreen handles PermissionPermanentlyDeniedFailure and triggers openAppSettings',
      (tester) async {
        final location = _ConfigurableLocationService(
          failureToThrow: const PermissionPermanentlyDeniedFailure(),
        );
        await tester.pumpWidget(_buildApp(locationService: location));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(find.text('Permiso de ubicación bloqueado'), findsOneWidget);
        expect(find.text('Abrir ajustes de la app'), findsOneWidget);

        await tester.tap(find.text('Abrir ajustes de la app'));
        await tester.pumpAndSettle();
        expect(location.openAppSettingsCalls, 1);
      },
    );

    testWidgets(
      'NearbyHospitalsScreen displays empty state when no facilities are found',
      (tester) async {
        await tester.pumpWidget(
          _buildApp(
            healthApiService: _ConfigurableHealthApiService(
              facilities: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(find.text('Sin centros registrados en 5 km'), findsOneWidget);
        expect(find.text('Buscar de nuevo'), findsOneWidget);
        expect(find.byType(FilterChip), findsNothing);
      },
    );

    testWidgets(
      'NearbyHospitalsScreen filters facilities by type and recovers from empty filter result',
      (tester) async {
        await tester.pumpWidget(
          _buildApp(
            healthApiService: _ConfigurableHealthApiService(
              facilities: const [
                HealthFacility(
                  id: 'h1',
                  name: 'Hospital San Ignacio',
                  type: HealthFacilityType.hospital,
                  latitude: 4.628,
                  longitude: -74.064,
                  distanceKm: 0.4,
                  isEmergency24h: true,
                ),
                HealthFacility(
                  id: 'c1',
                  name: 'Clínica del Norte',
                  type: HealthFacilityType.clinic,
                  latitude: 4.630,
                  longitude: -74.060,
                  distanceKm: 0.9,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();

        expect(find.text('Hospital San Ignacio'), findsOneWidget);
        expect(find.text('Clínica del Norte'), findsOneWidget);

        // Filtra por Clínica.
        await tester.tap(find.widgetWithText(FilterChip, 'Clínica'));
        await tester.pumpAndSettle();
        expect(find.text('Clínica del Norte'), findsOneWidget);
        expect(find.text('Hospital San Ignacio'), findsNothing);

        // Filtra por Centro Médico (sin resultados -> ofrece "Mostrar todos").
        await tester.tap(find.widgetWithText(FilterChip, 'Centro Médico'));
        await tester.pumpAndSettle();
        expect(find.text('Sin resultados para este filtro'), findsOneWidget);

        await tester.tap(find.text('Mostrar todos'));
        await tester.pumpAndSettle();
        expect(find.text('Hospital San Ignacio'), findsOneWidget);
        expect(find.text('Clínica del Norte'), findsOneWidget);
      },
    );
  });

  group('Interactive Profile and History flows', () {
    testWidgets(
      'ProfileScreen validates and saves medical profile and rejects duplicate emergency contact',
      (tester) async {
        final storage = _InMemorySecureStorage(
          initialProfile: const EmergencyProfile(
            contacts: [
              EmergencyContact(
                id: 'c1',
                name: 'Pedro Gómez',
                relationship: 'Padre',
                phone: '+573001112233',
              ),
            ],
          ),
        );
        await tester.pumpWidget(_buildApp(secureStorageService: storage));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();

        // Rechaza contacto con número duplicado.
        await tester.tap(find.text('Agregar'));
        await tester.pumpAndSettle();

        final dialogFields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(dialogFields.at(0), 'Otro Contacto');
        await tester.enterText(dialogFields.at(1), 'Amigo');
        await tester.enterText(dialogFields.at(2), '+57 300 111 2233');
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Este número ya está registrado como contacto de emergencia.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(storage.currentProfile.contacts.length, 1);

        // Intenta guardar ficha médica con nombre vacío -> valida formulario.
        final saveBtn = find.text('Guardar ficha segura');
        await tester.drag(find.byType(ListView).first, const Offset(0, -450));
        await tester.pumpAndSettle();
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('Tu nombre es obligatorio.'), findsOneWidget);

        // Completa ficha médica válida y guarda.
        await tester.drag(find.byType(ListView).first, const Offset(0, 350));
        await tester.pumpAndSettle();
        final nameField = find.widgetWithText(
          TextFormField,
          'Nombre completo *',
        );
        await tester.enterText(nameField, 'Elena Torres');
        final allergiesField = find.widgetWithText(
          TextFormField,
          'Alergias conocidas (opcional)',
        );
        await tester.enterText(allergiesField, 'Aspirina');
        final notesField = find.widgetWithText(
          TextFormField,
          'Condiciones médicas / notas (opcional)',
        );
        await tester.enterText(notesField, 'Hipertensión controlada');

        await tester.drag(find.byType(ListView).first, const Offset(0, -350));
        await tester.pumpAndSettle();
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Ficha médica guardada de forma segura.'),
          findsOneWidget,
        );
        expect(storage.currentProfile.fullName, 'Elena Torres');
        expect(storage.currentProfile.allergies, 'Aspirina');
        expect(storage.currentProfile.medicalNotes, 'Hipertensión controlada');
      },
    );

    testWidgets(
      'HistoryScreen opens incident detail bottom sheet and clears history on confirmation',
      (tester) async {
        final historyStorage = _InMemoryHistoryStorage(
          initialItems: [
            IncidentRecord(
              id: 'inc-1',
              timestamp: DateTime(2026, 12, 16, 9, 30),
              severity: CrashSeverity.critical,
              severityScore: 94,
              peakGForce: 5.8,
              peakAngularVelocity: 6.2,
              outcome: IncidentOutcome.dispatched,
              reason: 'Impacto crítico con inmovilidad confirmada.',
              latitude: 4.61012,
              longitude: -74.08123,
              address: 'Calle 26 # 13-19, Bogotá',
              nearestHospitalName: 'Hospital San José',
              isSimulated: true,
            ),
          ],
        );

        await tester.pumpWidget(
          _buildApp(historyStorageService: historyStorage),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();

        expect(find.text('1 evento(s) registrados'), findsOneWidget);
        expect(find.text('Alerta enviada'), findsOneWidget);

        // Abre el bottom sheet de detalle del incidente.
        await tester.tap(find.text('Alerta enviada'));
        await tester.pumpAndSettle();

        expect(find.text('Detalle del Incidente'), findsOneWidget);
        expect(find.text('Calle 26 # 13-19, Bogotá'), findsOneWidget);
        expect(find.text('4.61012, -74.08123'), findsOneWidget);
        expect(find.text('Hospital San José'), findsOneWidget);
        expect(
          find.text('Impacto crítico con inmovilidad confirmada.'),
          findsWidgets,
        );

        // Cierra el bottom sheet.
        Navigator.of(tester.element(find.text('Detalle del Incidente'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Detalle del Incidente'), findsNothing);

        // Limpia el historial tras confirmar en el diálogo.
        await tester.tap(find.text('Limpiar'));
        await tester.pumpAndSettle();

        expect(find.text('Limpiar historial'), findsOneWidget);
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();

        expect(find.text('Sin incidentes registrados'), findsOneWidget);
      },
    );
  });

  group('Narrow 360x640 layout with 1.3x text scaling', () {
    testWidgets(
      'all main screens and detail bottom sheet render with zero overflows at 360x640 and TextScaler.linear(1.3)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final flutterErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          flutterErrors.add(details);
          previousOnError?.call(details);
        };
        addTearDown(() {
          FlutterError.onError = previousOnError;
        });

        await tester.pumpWidget(
          _buildApp(
            locationService: _ConfigurableLocationService(),
            healthApiService: _ConfigurableHealthApiService(
              facilities: const [
                HealthFacility(
                  id: 'h1',
                  name: 'Hospital Universitario Metropolitano de Urgencias',
                  type: HealthFacilityType.hospital,
                  latitude: 4.612,
                  longitude: -74.082,
                  distanceKm: 0.45,
                  address: 'Avenida Circunvalar # 45-80, Sector Norte',
                  phone: '+576013456789',
                  isEmergency24h: true,
                ),
                HealthFacility(
                  id: 'c1',
                  name: 'Clínica Integral de Especialistas',
                  type: HealthFacilityType.clinic,
                  latitude: 4.615,
                  longitude: -74.085,
                  distanceKm: 1.2,
                  address: 'Calle 72 # 11-20',
                ),
              ],
            ),
            secureStorageService: _InMemorySecureStorage(
              initialProfile: const EmergencyProfile(
                fullName: 'María Fernanda Rodríguez Castañeda',
                bloodType: 'AB+',
                allergies: 'Penicilina, mariscos y látex',
                medicalNotes: 'Asma persistente leve, usa inhalador',
                countdownSeconds: 15,
                contacts: [
                  EmergencyContact(
                    id: 'c1',
                    name: 'Alejandro Gutiérrez Villalobos',
                    relationship: 'Cónyuge',
                    phone: '+573001112233',
                  ),
                ],
              ),
            ),
            historyStorageService: _InMemoryHistoryStorage(
              initialItems: [
                IncidentRecord(
                  id: 'inc-layout-1',
                  timestamp: DateTime(2026, 12, 16, 11, 45),
                  severity: CrashSeverity.critical,
                  severityScore: 96,
                  peakGForce: 6.1,
                  peakAngularVelocity: 5.4,
                  outcome: IncidentOutcome.dispatched,
                  reason: 'Impacto de alta severidad detectado con pérdida de movimiento posterior.',
                  latitude: 4.610,
                  longitude: -74.081,
                  address: 'Carrera 10 # 20-30, Bogotá',
                  nearestHospitalName:
                      'Hospital Universitario Metropolitano de Urgencias',
                  isSimulated: true,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Confirma que el escalado de texto 1.3x está activo en el árbol.
        expect(
          MediaQuery.textScalerOf(tester.element(find.text('Monitor')))
              .scale(10),
          closeTo(const TextScaler.linear(1.3).scale(10), 0.001),
        );

        // 1. MonitorScreen (incluye escudo activo + simulador expandido + tarjeta moderada).
        await tester.tap(find.text('Activar escudo'));
        await tester.pumpAndSettle();
        await _tapSimulatorButton(
          tester,
          'Simular caída moderada (verificación)',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. SosCountdownScreen (incluye Tarjeta Médica ICE, contexto y vista previa).
        final pedirSosBtn = find.text('Pedir SOS');
        await tester.scrollUntilVisible(
          pedirSosBtn,
          200,
          scrollable: find.descendant(
            of: find.byType(MonitorScreen),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(pedirSosBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('ALERTA CRASH SOS'), findsOneWidget);
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -350),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, 350),
        );
        await tester.pump();
        final cancelBtn = find.text('ESTOY BIEN — CANCELAR ALERTA');
        await tester.ensureVisible(cancelBtn);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();
        ScaffoldMessenger.of(tester.element(find.byType(MonitorScreen)))
            .clearSnackBars();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. NearbyHospitalsScreen.
        await tester.tap(find.text('Hospitales'));
        await tester.pumpAndSettle();
        expect(
          find.text('Hospital Universitario Metropolitano de Urgencias'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // 4. HistoryScreen + bottom sheet de detalle.
        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();
        final dispatchedCard = find.text('Alerta enviada');
        await tester.scrollUntilVisible(
          dispatchedCard,
          200,
          scrollable: find.descendant(
            of: find.byType(HistoryScreen),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(dispatchedCard, findsOneWidget);
        await tester.tap(dispatchedCard);
        await tester.pumpAndSettle();
        expect(find.text('Detalle del Incidente'), findsOneWidget);
        expect(tester.takeException(), isNull);

        Navigator.of(tester.element(find.text('Detalle del Incidente'))).pop();
        await tester.pumpAndSettle();

        // 5. ProfileScreen (incluye scroll completo hasta el botón guardar).
        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();
        final saveProfileBtn = find.text('Guardar ficha segura');
        await tester.scrollUntilVisible(
          saveProfileBtn,
          200,
          scrollable: find.descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(saveProfileBtn, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(flutterErrors, isEmpty);
      },
    );
  });
}
