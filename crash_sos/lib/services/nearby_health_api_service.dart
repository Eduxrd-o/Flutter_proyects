import 'dart:async';
import 'dart:convert';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:http/http.dart' as http;

abstract class NearbyHealthApiService {
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = AppConfig.nearbySearchRadiusMeters,
  });
}

/// Consulta centros de salud (hospitales, clínicas, consultorios) en OpenStreetMap
/// mediante Overpass API con conmutación automática a servidor espejo.
class OverpassNearbyHealthService implements NearbyHealthApiService {
  OverpassNearbyHealthService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = AppConfig.nearbySearchRadiusMeters,
  }) async {
    if (!GeoUtils.isValidCoordinate(latitude, longitude)) {
      throw const ValidationFailure('Coordenadas GPS inválidas para buscar centros médicos.');
    }

    final query = '''
[out:json][timeout:10];
(
  nwr["amenity"~"^(hospital|clinic|doctors)\$"](around:$radiusMeters,${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)});
);
out center 30;
''';

    final endpoints = [
      AppConfig.overpassPrimaryUrl,
      AppConfig.overpassMirrorUrl,
    ];

    AppFailure? lastFailure;
    for (final endpoint in endpoints) {
      try {
        final response = await _client.post(
          Uri.parse(endpoint),
          headers: const {
            'User-Agent': AppConfig.userAgent,
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'Accept': 'application/json',
          },
          body: {'data': query},
        ).timeout(AppConfig.apiTimeout);

        if (response.statusCode != 200) {
          lastFailure = NetworkFailure(
            'El servicio de mapas médicos respondió con estado HTTP ${response.statusCode}.',
          );
          continue;
        }

        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          lastFailure = const NetworkFailure(
            'La respuesta de centros médicos tiene un formato inesperado.',
          );
          continue;
        }

        return _parseFacilities(
          decoded: decoded,
          originLat: latitude,
          originLon: longitude,
        );
      } on TimeoutException {
        lastFailure = const TimeoutFailure(
          'El servicio de centros de salud tardó demasiado en responder.',
        );
      } catch (_) {
        lastFailure = const NetworkFailure(
          'Sin conexión para consultar hospitales cercanos. Verifica tu red.',
        );
      }
    }

    throw lastFailure ??
        const NetworkFailure('No fue posible consultar hospitales cercanos.');
  }

  List<HealthFacility> _parseFacilities({
    required Map<String, dynamic> decoded,
    required double originLat,
    required double originLon,
  }) {
    final elements = decoded['elements'];
    if (elements is! List) return const [];

    final facilities = <HealthFacility>[];
    final seenNames = <String>{};

    for (final item in elements) {
      if (item is! Map<String, dynamic>) continue;
      final tags = item['tags'];
      if (tags is! Map<String, dynamic>) continue;

      final double? lat = (item['lat'] as num?)?.toDouble() ??
          ((item['center'] is Map<String, dynamic>)
              ? (item['center']['lat'] as num?)?.toDouble()
              : null);
      final double? lon = (item['lon'] as num?)?.toDouble() ??
          ((item['center'] is Map<String, dynamic>)
              ? (item['center']['lon'] as num?)?.toDouble()
              : null);

      if (lat == null || lon == null || !GeoUtils.isValidCoordinate(lat, lon)) {
        continue;
      }

      final amenity = tags['amenity']?.toString();
      final type = HealthFacilityType.fromOsmAmenity(amenity);
      final rawName = (tags['name'] ?? tags['official_name'])?.toString().trim();
      final name = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : '${type.label} sin nombre registrado';

      final dedupKey = '${name.toLowerCase()}_${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}';
      if (seenNames.contains(dedupKey)) continue;
      seenNames.add(dedupKey);

      final distanceKm = GeoUtils.distanceKm(
        startLat: originLat,
        startLon: originLon,
        endLat: lat,
        endLon: lon,
      );

      final street = tags['addr:street']?.toString().trim();
      final houseNumber = tags['addr:housenumber']?.toString().trim();
      final fullAddress = tags['addr:full']?.toString().trim() ??
          (street != null && street.isNotEmpty
              ? (houseNumber != null && houseNumber.isNotEmpty
                  ? '$street $houseNumber'
                  : street)
              : null);

      final phone = (tags['phone'] ??
              tags['contact:phone'] ??
              tags['emergency:phone'])
          ?.toString()
          .trim();

      final is24h = tags['opening_hours']?.toString().contains('24/7') == true ||
          tags['emergency']?.toString().toLowerCase() == 'yes';

      facilities.add(
        HealthFacility(
          id: '${item['type']}_${item['id']}',
          name: name,
          type: type,
          latitude: lat,
          longitude: lon,
          distanceKm: distanceKm,
          address: fullAddress,
          phone: phone,
          isEmergency24h: is24h,
        ),
      );
    }

    facilities.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return facilities.take(15).toList(growable: false);
  }
}
