import 'dart:convert';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('NominatimGeocodingService', () {
    test('parses structured address cleanly', () async {
      final client = MockClient((request) async {
        expect(request.headers['User-Agent'], isNotEmpty);
        return http.Response(
          jsonEncode({
            'address': {
              'road': 'Carrera 7',
              'house_number': '32-16',
              'suburb': 'Chapinero',
              'city': 'Bogotá',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = NominatimGeocodingService(client: client);
      final address = await service.reverseGeocode(
        latitude: 4.628,
        longitude: -74.065,
      );

      expect(address, 'Carrera 7 32-16, Chapinero, Bogotá');
    });

    test('throws NetworkFailure on HTTP 500', () async {
      final client = MockClient((_) async => http.Response('error', 500));
      final service = NominatimGeocodingService(client: client);

      expect(
        () => service.reverseGeocode(latitude: 4.628, longitude: -74.065),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('throws ValidationFailure for out-of-range coordinates', () async {
      final service = NominatimGeocodingService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      expect(
        () => service.reverseGeocode(latitude: 120.0, longitude: 0.0),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('OverpassNearbyHealthService', () {
    test('parses nodes and ways, sorts ascending by Haversine distance, and falls back to mirror', () async {
      int calls = 0;
      final client = MockClient((request) async {
        calls++;
        if (calls == 1) {
          // Simula saturación del servidor principal (HTTP 504).
          return http.Response('Gateway Timeout', 504);
        }
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'type': 'way',
                'id': 200,
                'center': {'lat': 4.650, 'lon': -74.080},
                'tags': {
                  'amenity': 'hospital',
                  'name': 'Hospital Lejano',
                  'emergency': 'yes',
                },
              },
              {
                'type': 'node',
                'id': 100,
                'lat': 4.611,
                'lon': -74.081,
                'tags': {
                  'amenity': 'clinic',
                  'name': 'Clínica Cercana',
                  'phone': '+576011234567',
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OverpassNearbyHealthService(client: client);
      final list = await service.findNearbyFacilities(
        latitude: 4.610,
        longitude: -74.081,
      );

      expect(calls, 2);
      expect(list.length, 2);
      expect(list.first.name, 'Clínica Cercana');
      expect(list.first.type, HealthFacilityType.clinic);
      expect(list.last.name, 'Hospital Lejano');
      expect(list.last.isEmergency24h, isTrue);
      expect(list.first.distanceKm, lessThan(list.last.distanceKm));
    });

    test('throws NetworkFailure when both primary and mirror fail', () async {
      final client = MockClient((_) async => http.Response('down', 503));
      final service = OverpassNearbyHealthService(client: client);

      expect(
        () => service.findNearbyFacilities(latitude: 4.61, longitude: -74.08),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });
}
