import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SpyHttpClient extends http.BaseClient {
  _SpyHttpClient(this._inner);

  final http.Client _inner;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request);

  @override
  void close() {
    closed = true;
    _inner.close();
  }
}

void main() {
  group('NominatimGeocodingService', () {
    test('parses structured address cleanly and decodes UTF-8 tildes and ñ without charset header', () async {
      final client = MockClient((request) async {
        expect(request.headers['User-Agent'], isNotEmpty);
        final rawJson = jsonEncode({
          'address': {
            'road': 'Avenida España',
            'house_number': '32-16',
            'suburb': 'Clínica España',
            'city': 'Bogotá',
          },
        });
        // Sin header charset=utf-8 para asegurar que decodifica response.bodyBytes en UTF-8.
        return http.Response.bytes(
          utf8.encode(rawJson),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = NominatimGeocodingService(client: client);
      final address = await service.reverseGeocode(
        latitude: 4.628,
        longitude: -74.065,
      );

      expect(address, 'Avenida España 32-16, Clínica España, Bogotá');
    });

    test('handles HTTP 429 with clear rate-limit NetworkFailure', () async {
      final client = MockClient(
        (_) async => http.Response('Too Many Requests', 429),
      );
      final service = NominatimGeocodingService(client: client);

      await expectLater(
        () => service.reverseGeocode(latitude: 4.628, longitude: -74.065),
        throwsA(
          isA<NetworkFailure>().having(
            (e) => e.message,
            'message',
            contains('límite'),
          ),
        ),
      );
    });

    test('uses short in-memory cache rounded to 3 decimals and refreshes after TTL', () async {
      int calls = 0;
      DateTime now = DateTime(2026, 12, 15, 12, 0, 0);
      final client = MockClient((_) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'display_name': 'Clínica España #$calls'})),
          200,
        );
      });

      final service = NominatimGeocodingService(
        client: client,
        cacheTtl: const Duration(seconds: 60),
        clock: () => now,
      );

      final first = await service.reverseGeocode(
        latitude: 4.62811,
        longitude: -74.06512,
      );
      // Coordenada muy cercana con el mismo redondeo a 3 decimales -> hit de caché.
      final second = await service.reverseGeocode(
        latitude: 4.62849,
        longitude: -74.06549,
      );

      expect(calls, 1);
      expect(first, 'Clínica España #1');
      expect(second, 'Clínica España #1');

      // Al vencer el TTL debe consultar nuevamente.
      now = now.add(const Duration(seconds: 61));
      final third = await service.reverseGeocode(
        latitude: 4.62811,
        longitude: -74.06512,
      );
      expect(calls, 2);
      expect(third, 'Clínica España #2');
    });

    test('dispose does not close externally injected http.Client', () {
      final spy = _SpyHttpClient(
        MockClient((_) async => http.Response('{}', 200)),
      );
      final service = NominatimGeocodingService(client: spy);
      service.dispose();
      expect(spy.closed, isFalse);
      spy.close();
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
    test('sends [timeout:10] and out center qt 80, decodes UTF-8, sorts ascending and falls back to private.coffee mirror', () async {
      final requestedHosts = <String>[];
      String? capturedQuery;
      final client = MockClient((request) async {
        requestedHosts.add(request.url.toString());
        capturedQuery = request.bodyFields['data'];
        if (requestedHosts.length == 1) {
          // Simula saturación del servidor principal (HTTP 504).
          return http.Response('Gateway Timeout', 504);
        }
        final rawJson = jsonEncode({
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
                'name': 'Clínica España',
                'phone': '+576011234567',
              },
            },
          ],
        });
        // Sin charset=utf-8 para validar decodificación explícita de response.bodyBytes.
        return http.Response.bytes(
          utf8.encode(rawJson),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = OverpassNearbyHealthService(client: client);
      final list = await service.findNearbyFacilities(
        latitude: 4.610,
        longitude: -74.081,
      );

      expect(capturedQuery, contains('[timeout:10]'));
      expect(capturedQuery, contains('out center qt 80;'));
      expect(requestedHosts, [
        AppConfig.overpassPrimaryUrl,
        AppConfig.overpassMirrorUrl,
      ]);
      expect(AppConfig.overpassMirrorUrl, contains('overpass.private.coffee'));
      expect(list.length, 2);
      expect(list.first.name, 'Clínica España');
      expect(list.first.type, HealthFacilityType.clinic);
      expect(list.last.name, 'Hospital Lejano');
      expect(list.last.isEmergency24h, isTrue);
      expect(list.first.distanceKm, lessThan(list.last.distanceKm));
    });

    test('returns empty list on HTTP 200 with elements: [] without triggering network error or fallback', () async {
      int calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'elements': const <Object>[]})),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = OverpassNearbyHealthService(client: client);
      final list = await service.findNearbyFacilities(
        latitude: 4.610,
        longitude: -74.081,
      );

      expect(calls, 1);
      expect(list, isEmpty);
    });

    test('falls back to Nominatim Search when all Overpass mirrors fail and sorts by Haversine distance', () async {
      final requestedUris = <Uri>[];
      final client = MockClient((request) async {
        requestedUris.add(request.url);
        if (request.url.path.contains('interpreter')) {
          return http.Response('Gateway Timeout', 504);
        }
        expect(request.url.path, '/search');
        expect(request.url.queryParameters['format'], 'jsonv2');
        expect(request.url.queryParameters['q'], 'hospital');
        expect(request.url.queryParameters['bounded'], '1');
        expect(request.url.queryParameters['viewbox'], isNotEmpty);

        final nominatimJson = jsonEncode([
          {
            'place_id': 901,
            'osm_type': 'way',
            'osm_id': 5001,
            'lat': '4.6300',
            'lon': '-74.0810',
            'name': 'Hospital Regional Norte',
            'category': 'amenity',
            'type': 'hospital',
            'display_name': 'Hospital Regional Norte, Calle 45, Bogotá',
            'address': {'road': 'Calle 45', 'suburb': 'Chapinero'},
            'extratags': {'emergency': 'yes', 'phone': '+576015550000'},
          },
          {
            'place_id': 902,
            'osm_type': 'node',
            'osm_id': 5002,
            'lat': '4.6120',
            'lon': '-74.0812',
            'name': 'Clínica Central Urgencias',
            'category': 'amenity',
            'type': 'clinic',
            'display_name': 'Clínica Central Urgencias, Carrera 10, Bogotá',
          },
          {
            // Entrada sin coordenadas válidas debe ignorarse.
            'place_id': 903,
            'lat': 'invalid',
            'lon': '-74.08',
            'name': 'Registro Inválido',
          },
        ]);
        return http.Response.bytes(
          utf8.encode(nominatimJson),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = OverpassNearbyHealthService(client: client);
      final list = await service.findNearbyFacilities(
        latitude: 4.610,
        longitude: -74.081,
      );

      expect(requestedUris.length, 3);
      expect(list.length, 2);
      expect(list.first.name, 'Clínica Central Urgencias');
      expect(list.first.type, HealthFacilityType.clinic);
      expect(list.last.name, 'Hospital Regional Norte');
      expect(list.last.isEmergency24h, isTrue);
      expect(list.last.phone, '+576015550000');
      expect(list.first.distanceKm, lessThan(list.last.distanceKm));
    });

    test('handles HTTP 429 with ServiceUnavailableFailure mentioning límite (not offline)', () async {
      final client = MockClient(
        (_) async => http.Response('Too Many Requests', 429),
      );
      final service = OverpassNearbyHealthService(client: client);

      await expectLater(
        () => service.findNearbyFacilities(latitude: 4.61, longitude: -74.08),
        throwsA(
          isA<ServiceUnavailableFailure>()
              .having((e) => e.message, 'message', contains('límite'))
              .having(
                (e) => e.message,
                'not offline',
                isNot(contains('Sin conexión a internet')),
              ),
        ),
      );
    });

    test('differentiates SocketException (offline) vs TimeoutException vs HTTP 503 busy', () async {
      final offlineService = OverpassNearbyHealthService(
        client: MockClient(
          (_) async => throw const SocketException('No route to host'),
        ),
      );
      await expectLater(
        () => offlineService.findNearbyFacilities(
          latitude: 4.61,
          longitude: -74.08,
        ),
        throwsA(
          isA<NetworkFailure>()
              .having(
                (e) => e,
                'not busy',
                isNot(isA<ServiceUnavailableFailure>()),
              )
              .having(
                (e) => e.message,
                'message',
                contains('Sin conexión a internet'),
              ),
        ),
      );

      final timeoutService = OverpassNearbyHealthService(
        client: MockClient((_) async => throw TimeoutException('slow')),
      );
      await expectLater(
        () => timeoutService.findNearbyFacilities(
          latitude: 4.61,
          longitude: -74.08,
        ),
        throwsA(isA<TimeoutFailure>()),
      );
    });

    test(
      'uses short in-memory cache keyed by 3-decimal coordinates and radius',
      () async {
        int calls = 0;
        DateTime now = DateTime(2026, 12, 15, 12, 0, 0);
        final client = MockClient((_) async {
          calls++;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'elements': [
                  {
                    'type': 'node',
                    'id': calls,
                    'lat': 4.611,
                    'lon': -74.081,
                    'tags': {
                      'amenity': 'clinic',
                      'name': 'Clínica España #$calls',
                    },
                  },
                ],
              }),
            ),
            200,
          );
        });

        final service = OverpassNearbyHealthService(
          client: client,
          cacheTtl: const Duration(seconds: 60),
          clock: () => now,
        );

        final first = await service.findNearbyFacilities(
          latitude: 4.6101,
          longitude: -74.0811,
          radiusMeters: 5000,
        );
        // Mismo redondeo a 3 decimales y mismo radio -> no dispara HTTP.
        final second = await service.findNearbyFacilities(
          latitude: 4.6104,
          longitude: -74.0814,
          radiusMeters: 5000,
        );
        expect(calls, 1);
        expect(first.first.name, 'Clínica España #1');
        expect(second.first.name, 'Clínica España #1');

        // Distinto radio -> nueva consulta HTTP.
        final differentRadius = await service.findNearbyFacilities(
          latitude: 4.6101,
          longitude: -74.0811,
          radiusMeters: 3000,
        );
        expect(calls, 2);
        expect(differentRadius.first.name, 'Clínica España #2');

        // Al expirar TTL para el primer radio -> nueva consulta HTTP.
        now = now.add(const Duration(seconds: 61));
        final afterExpiry = await service.findNearbyFacilities(
          latitude: 4.6101,
          longitude: -74.0811,
          radiusMeters: 5000,
        );
        expect(calls, 3);
        expect(afterExpiry.first.name, 'Clínica España #3');
      },
    );

    test('dispose does not close externally injected http.Client', () {
      final spy = _SpyHttpClient(
        MockClient((_) async => http.Response('{}', 200)),
      );
      final service = OverpassNearbyHealthService(client: spy);
      service.dispose();
      expect(spy.closed, isFalse);
      spy.close();
    });

    test('throws ServiceUnavailableFailure when both primary, mirror and fallback return 503', () async {
      final client = MockClient((_) async => http.Response('down', 503));
      final service = OverpassNearbyHealthService(client: client);

      expect(
        () => service.findNearbyFacilities(latitude: 4.61, longitude: -74.08),
        throwsA(
          isA<ServiceUnavailableFailure>().having(
            (e) => e.message,
            'message',
            contains('temporalmente ocupado'),
          ),
        ),
      );
    });
  });
}
