import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyLocationService implements LocationService {
  Object? failureToThrow;
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;

  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    if (failureToThrow != null) throw failureToThrow!;
    return LocationSnapshot(
      latitude: -0.18065,
      longitude: -78.46784,
      timestamp: DateTime(2026, 12, 16, 9, 0),
    );
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() => const Stream.empty();

  @override
  Future<bool> openAppSettings() async {
    appSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsCalls++;
    return true;
  }
}

class _StubGeocodingService implements GeocodingApiService {
  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async =>
      'Av. Amazonas, Quito';
}

class _SpyHealthApiService implements NearbyHealthApiService {
  _SpyHealthApiService({this.facilities = const []});

  List<HealthFacility> facilities;
  Object? failureToThrow;
  int calls = 0;

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async {
    calls++;
    if (failureToThrow != null) throw failureToThrow!;
    return facilities;
  }
}

class _SpyDispatchService implements SosDispatchService {
  AppFailure? failureToThrow;
  final List<String> calledPhones = [];
  final List<(double, double)> directionTargets = [];

  @override
  Future<void> openDirections({
    required double latitude,
    required double longitude,
  }) async {
    directionTargets.add((latitude, longitude));
    if (failureToThrow != null) throw failureToThrow!;
  }

  @override
  Future<void> placeCall(String phoneNumber) async {
    calledPhones.add(phoneNumber);
    if (failureToThrow != null) throw failureToThrow!;
  }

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

const _sampleFacilities = <HealthFacility>[
  HealthFacility(
    id: 'h-1',
    name: 'Hospital Metropolitano',
    type: HealthFacilityType.hospital,
    latitude: -0.181,
    longitude: -78.468,
    distanceKm: 0.4,
    phone: '+593 2 399 8000',
    isEmergency24h: true,
  ),
  HealthFacility(
    id: 'c-1',
    name: 'Clínica Pasteur',
    type: HealthFacilityType.clinic,
    latitude: -0.183,
    longitude: -78.470,
    distanceKm: 0.9,
    phone: '',
  ),
  HealthFacility(
    id: 'd-1',
    name: 'Consultorio Central',
    type: HealthFacilityType.doctors,
    latitude: -0.185,
    longitude: -78.472,
    distanceKm: 1.3,
  ),
];

void main() {
  group('NearbyHealthController filtering & states', () {
    test(
      'filters by facility type locally without re-querying Overpass API',
      () async {
        final healthApi = _SpyHealthApiService(facilities: _sampleFacilities);
        final controller = NearbyHealthController(
          locationService: _SpyLocationService(),
          geocodingService: _StubGeocodingService(),
          healthApiService: healthApi,
          dispatchService: _SpyDispatchService(),
        );
        addTearDown(controller.dispose);

        await controller.refresh();

        expect(controller.state, NearbyLoadState.loaded);
        expect(controller.location?.address, 'Av. Amazonas, Quito');
        expect(healthApi.calls, 1);
        expect(controller.selectedFilter, isNull);
        expect(controller.filteredFacilities, hasLength(3));

        controller.setFilter(HealthFacilityType.hospital);
        expect(
          controller.filteredFacilities.map((f) => f.id).toList(),
          ['h-1'],
        );

        controller.setFilter(HealthFacilityType.clinic);
        expect(
          controller.filteredFacilities.map((f) => f.id).toList(),
          ['c-1'],
        );

        controller.setFilter(HealthFacilityType.doctors);
        expect(
          controller.filteredFacilities.map((f) => f.id).toList(),
          ['d-1'],
        );

        controller.setFilter(null);
        expect(controller.filteredFacilities, hasLength(3));
        // Cambiar filtros locales nunca debe re-invocar la API.
        expect(healthApi.calls, 1);
      },
    );

    test('sets NearbyLoadState.empty when API returns no facilities', () async {
      final controller = NearbyHealthController(
        locationService: _SpyLocationService(),
        geocodingService: _StubGeocodingService(),
        healthApiService: _SpyHealthApiService(facilities: const []),
        dispatchService: _SpyDispatchService(),
      );
      addTearDown(controller.dispose);

      await controller.refresh();

      expect(controller.state, NearbyLoadState.empty);
      expect(controller.allFacilities, isEmpty);
      expect(controller.failure, isNull);
    });
  });

  group('NearbyHealthController dispatch delegation & error handling', () {
    test(
      'callFacility and openDirections delegate cleanly and return friendly error on DispatchFailure',
      () async {
        final dispatch = _SpyDispatchService();
        final controller = NearbyHealthController(
          locationService: _SpyLocationService(),
          geocodingService: _StubGeocodingService(),
          healthApiService: _SpyHealthApiService(facilities: _sampleFacilities),
          dispatchService: dispatch,
        );
        addTearDown(controller.dispose);

        final hospital = _sampleFacilities[0];
        final clinicNoPhone = _sampleFacilities[1];
        final doctorNullPhone = _sampleFacilities[2];

        // Sin teléfono (vacío o null) devuelve mensaje amigable sin invocar dispatch.
        expect(
          await controller.callFacility(clinicNoPhone),
          'Este centro no tiene teléfono registrado en OpenStreetMap.',
        );
        expect(
          await controller.callFacility(doctorNullPhone),
          'Este centro no tiene teléfono registrado en OpenStreetMap.',
        );
        expect(dispatch.calledPhones, isEmpty);

        // Llamada y navegación exitosas devuelven null.
        expect(await controller.callFacility(hospital), isNull);
        expect(dispatch.calledPhones, ['+593 2 399 8000']);

        expect(await controller.openDirections(hospital), isNull);
        expect(dispatch.directionTargets, [(-0.181, -78.468)]);

        // DispatchFailure se transforma en String amigable para la UI.
        dispatch.failureToThrow = const DispatchFailure(
          'No se pudo abrir la app externa.',
        );
        expect(
          await controller.callFacility(hospital),
          'No se pudo abrir la app externa.',
        );
        expect(
          await controller.openDirections(hospital),
          'No se pudo abrir la app externa.',
        );
      },
    );

    test(
      'preserves exact AppFailure subtypes (permissions, GPS disabled, timeout) and delegates settings',
      () async {
        final location = _SpyLocationService();
        final healthApi = _SpyHealthApiService();
        final controller = NearbyHealthController(
          locationService: location,
          geocodingService: _StubGeocodingService(),
          healthApiService: healthApi,
          dispatchService: _SpyDispatchService(),
        );
        addTearDown(controller.dispose);

        final locationFailures = <AppFailure>[
          const PermissionDeniedFailure(),
          const PermissionPermanentlyDeniedFailure(),
          const LocationDisabledFailure(),
        ];

        for (final expected in locationFailures) {
          location.failureToThrow = expected;
          await controller.refresh();
          expect(controller.state, NearbyLoadState.error);
          expect(controller.failure, same(expected));
        }

        // TimeoutFailure proveniente de la API de centros de salud.
        location.failureToThrow = null;
        healthApi.failureToThrow = const TimeoutFailure();
        await controller.refresh();
        expect(controller.state, NearbyLoadState.error);
        expect(controller.failure, isA<TimeoutFailure>());

        await controller.openAppSettings();
        await controller.openLocationSettings();
        expect(location.appSettingsCalls, 1);
        expect(location.locationSettingsCalls, 1);
      },
    );
  });
}
