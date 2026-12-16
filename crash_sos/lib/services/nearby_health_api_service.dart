import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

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
/// mediante Overpass API con conmutación automática a servidor espejo y
/// respaldo por búsqueda de Nominatim si los servidores de Overpass están ocupados.
class OverpassNearbyHealthService implements NearbyHealthApiService {
  OverpassNearbyHealthService({
    http.Client? client,
    this.cacheTtl = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _clock = clock ?? DateTime.now;

  static const int _maxCacheEntries = 30;

  final http.Client _client;
  final bool _ownsClient;
  final Duration cacheTtl;
  final DateTime Function() _clock;
  final Map<String, _OverpassCacheEntry> _cache = {};

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  @override
  Future<List<HealthFacility>> findNearbyFacilities({
    required double latitude,
    required double longitude,
    int radiusMeters = AppConfig.nearbySearchRadiusMeters,
  }) async {
    if (!GeoUtils.isValidCoordinate(latitude, longitude)) {
      throw const ValidationFailure(
        'Coordenadas GPS inválidas para buscar centros médicos.',
      );
    }

    final cacheKey =
        '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}:$radiusMeters';
    final now = _clock();
    if (cacheTtl > Duration.zero) {
      final cached = _cache[cacheKey];
      if (cached != null) {
        if (now.isBefore(cached.expiresAt)) {
          return cached.facilities;
        }
        _cache.remove(cacheKey);
      }
    }

    final query =
        '''
[out:json][timeout:10];
(
  nwr["amenity"~"^(hospital|clinic|doctors)\$"](around:$radiusMeters,${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)});
);
out center qt 80;
''';

    final endpoints = [
      AppConfig.overpassPrimaryUrl,
      AppConfig.overpassMirrorUrl,
    ];

    AppFailure? lastFailure;
    for (final endpoint in endpoints) {
      try {
        final response = await _client
            .post(
              Uri.parse(endpoint),
              headers: const {
                'User-Agent': AppConfig.userAgent,
                'Content-Type':
                    'application/x-www-form-urlencoded; charset=UTF-8',
                'Accept': 'application/json',
              },
              body: {'data': query},
            )
            .timeout(AppConfig.apiTimeout);

        if (response.statusCode == 429) {
          lastFailure = const ServiceUnavailableFailure(
            'El servicio público de OpenStreetMap alcanzó su límite temporal (HTTP 429) y está ocupado. Intenta nuevamente en unos segundos.',
          );
          continue;
        }

        if (response.statusCode == 502 ||
            response.statusCode == 503 ||
            response.statusCode == 504 ||
            response.statusCode >= 500) {
          lastFailure = ServiceUnavailableFailure(
            'El servicio público de OpenStreetMap está temporalmente ocupado (HTTP ${response.statusCode}). Intenta nuevamente en unos segundos.',
          );
          continue;
        }

        if (response.statusCode != 200) {
          lastFailure = ServiceUnavailableFailure(
            'El servicio de mapas médicos respondió con estado HTTP ${response.statusCode}. Intenta nuevamente en unos segundos.',
          );
          continue;
        }

        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map<String, dynamic>) {
          lastFailure = const ServiceUnavailableFailure(
            'El servicio público de OpenStreetMap devolvió una respuesta inesperada. Intenta nuevamente en unos segundos.',
          );
          continue;
        }

        final remark = decoded['remark']?.toString().toLowerCase() ?? '';
        final elements = decoded['elements'];
        if (remark.isNotEmpty &&
            (remark.contains('timed out') || remark.contains('error')) &&
            (elements is! List || elements.isEmpty)) {
          lastFailure = const TimeoutFailure(
            'El servicio público de OpenStreetMap tardó demasiado en responder. Intenta nuevamente en unos segundos.',
          );
          continue;
        }

        final parsed = _parseFacilities(
          decoded: decoded,
          originLat: latitude,
          originLon: longitude,
        );
        if (cacheTtl > Duration.zero) {
          _storeInCache(cacheKey, parsed, now);
        }
        return parsed;
      } on TimeoutException {
        lastFailure = const TimeoutFailure(
          'El servicio público de OpenStreetMap tardó demasiado en responder. Intenta nuevamente en unos segundos.',
        );
      } on SocketException {
        lastFailure = const NetworkFailure(
          'Sin conexión a internet para consultar hospitales cercanos. Verifica tu red e intenta nuevamente.',
        );
      } on http.ClientException {
        lastFailure = const NetworkFailure(
          'Sin conexión a internet para consultar hospitales cercanos. Verifica tu red e intenta nuevamente.',
        );
      } on FormatException {
        lastFailure = const ServiceUnavailableFailure(
          'El servicio público de OpenStreetMap devolvió una respuesta incompleta. Intenta nuevamente en unos segundos.',
        );
      } catch (_) {
        lastFailure = const NetworkFailure(
          'No se pudo conectar con el servicio de mapas médicos. Verifica tu conexión a internet e intenta nuevamente.',
        );
      }
    }

    // Respaldo automático con Nominatim Search si todos los mirrors de Overpass fallan o expiran.
    final nominatimFacilities = await _searchWithNominatimFallback(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );
    if (nominatimFacilities != null && nominatimFacilities.isNotEmpty) {
      if (cacheTtl > Duration.zero) {
        _storeInCache(cacheKey, nominatimFacilities, now);
      }
      return nominatimFacilities;
    }

    throw lastFailure ??
        const ServiceUnavailableFailure(
          'El servicio público de OpenStreetMap está temporalmente ocupado. Intenta nuevamente en unos segundos.',
        );
  }

  Future<List<HealthFacility>?> _searchWithNominatimFallback({
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) async {
    final latDelta = radiusMeters / 111320.0;
    final cosLat = math.cos(latitude * math.pi / 180.0).abs().clamp(0.1, 1.0);
    final lonDelta = radiusMeters / (111320.0 * cosLat);

    final minLon = (longitude - lonDelta).clamp(-180.0, 180.0);
    final maxLon = (longitude + lonDelta).clamp(-180.0, 180.0);
    final minLat = (latitude - latDelta).clamp(-90.0, 90.0);
    final maxLat = (latitude + latDelta).clamp(-90.0, 90.0);

    final viewbox =
        '${minLon.toStringAsFixed(6)},${maxLat.toStringAsFixed(6)},${maxLon.toStringAsFixed(6)},${minLat.toStringAsFixed(6)}';

    final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/search').replace(
      queryParameters: {
        'format': 'jsonv2',
        'q': 'hospital',
        'viewbox': viewbox,
        'bounded': '1',
        'limit': '15',
        'addressdetails': '1',
        'extratags': '1',
        'accept-language': 'es',
      },
    );

    try {
      final response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': AppConfig.userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(AppConfig.apiTimeout);

      if (response.statusCode != 200) {
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        return null;
      }

      return _parseNominatimFacilities(
        items: decoded,
        originLat: latitude,
        originLon: longitude,
        radiusMeters: radiusMeters,
      );
    } catch (_) {
      return null;
    }
  }

  List<HealthFacility> _parseNominatimFacilities({
    required List<dynamic> items,
    required double originLat,
    required double originLon,
    required int radiusMeters,
  }) {
    final facilities = <HealthFacility>[];
    final seenKeys = <String>{};
    final maxDistanceKm = (radiusMeters / 1000.0) * 1.5;

    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;

      final lat = double.tryParse(item['lat']?.toString() ?? '');
      final lon = double.tryParse(item['lon']?.toString() ?? '');
      if (lat == null || lon == null || !GeoUtils.isValidCoordinate(lat, lon)) {
        continue;
      }

      final rawName = item['name']?.toString().trim();
      final displayName = item['display_name']?.toString().trim() ?? '';
      final fallbackName = displayName.isNotEmpty
          ? displayName.split(',').first.trim()
          : '';
      final name = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : fallbackName;
      if (name.isEmpty) continue;

      final distanceKm = GeoUtils.distanceKm(
        startLat: originLat,
        startLon: originLon,
        endLat: lat,
        endLon: lon,
      );
      if (distanceKm > maxDistanceKm) continue;

      final dedupKey =
          '${name.toLowerCase()}_${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}';
      if (seenKeys.contains(dedupKey)) continue;
      seenKeys.add(dedupKey);

      final rawType = item['type']?.toString() ?? item['category']?.toString();
      final type = HealthFacilityType.fromOsmAmenity(
        rawType == 'hospital' || rawType == 'clinic' || rawType == 'doctors'
            ? rawType
            : 'hospital',
      );

      String? address;
      final addrMap = item['address'];
      if (addrMap is Map<String, dynamic>) {
        final road = addrMap['road']?.toString().trim();
        final houseNumber = addrMap['house_number']?.toString().trim();
        final suburb = (addrMap['suburb'] ?? addrMap['neighbourhood'])
            ?.toString()
            .trim();
        final parts = <String>[
          if (road != null && road.isNotEmpty)
            (houseNumber != null && houseNumber.isNotEmpty
                ? '$road $houseNumber'
                : road),
          if (suburb != null && suburb.isNotEmpty) suburb,
        ];
        if (parts.isNotEmpty) {
          address = parts.join(', ');
        }
      }
      if (address == null && displayName.contains(',')) {
        final rest = displayName
            .split(',')
            .skip(1)
            .take(2)
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .join(', ');
        if (rest.isNotEmpty) {
          address = rest;
        }
      }

      String? phone;
      bool is24h = false;
      final extraTags = item['extratags'];
      if (extraTags is Map<String, dynamic>) {
        phone =
            (extraTags['phone'] ??
                    extraTags['contact:phone'] ??
                    extraTags['emergency:phone'])
                ?.toString()
                .trim();
        is24h =
            extraTags['opening_hours']?.toString().contains('24/7') == true ||
            extraTags['emergency']?.toString().toLowerCase() == 'yes';
      }

      final osmType = item['osm_type']?.toString() ?? 'nominatim';
      final osmId = item['osm_id'] ?? item['place_id'] ?? facilities.length;

      facilities.add(
        HealthFacility(
          id: '${osmType}_$osmId',
          name: name,
          type: type,
          latitude: lat,
          longitude: lon,
          distanceKm: distanceKm,
          address: address,
          phone: (phone != null && phone.isNotEmpty) ? phone : null,
          isEmergency24h: is24h,
        ),
      );
    }

    facilities.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return facilities.take(15).toList(growable: false);
  }

  void _storeInCache(
    String key,
    List<HealthFacility> facilities,
    DateTime now,
  ) {
    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = _OverpassCacheEntry(
      facilities: facilities,
      expiresAt: now.add(cacheTtl),
    );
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

      final double? lat =
          (item['lat'] as num?)?.toDouble() ??
          ((item['center'] is Map<String, dynamic>)
              ? (item['center']['lat'] as num?)?.toDouble()
              : null);
      final double? lon =
          (item['lon'] as num?)?.toDouble() ??
          ((item['center'] is Map<String, dynamic>)
              ? (item['center']['lon'] as num?)?.toDouble()
              : null);

      if (lat == null || lon == null || !GeoUtils.isValidCoordinate(lat, lon)) {
        continue;
      }

      final amenity = tags['amenity']?.toString();
      final type = HealthFacilityType.fromOsmAmenity(amenity);
      final rawName = (tags['name'] ?? tags['official_name'])
          ?.toString()
          .trim();
      final name = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : '${type.label} sin nombre registrado';

      final dedupKey =
          '${name.toLowerCase()}_${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}';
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
      final fullAddress =
          tags['addr:full']?.toString().trim() ??
          (street != null && street.isNotEmpty
              ? (houseNumber != null && houseNumber.isNotEmpty
                    ? '$street $houseNumber'
                    : street)
              : null);

      final phone =
          (tags['phone'] ?? tags['contact:phone'] ?? tags['emergency:phone'])
              ?.toString()
              .trim();

      final is24h =
          tags['opening_hours']?.toString().contains('24/7') == true ||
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

class _OverpassCacheEntry {
  const _OverpassCacheEntry({
    required this.facilities,
    required this.expiresAt,
  });

  final List<HealthFacility> facilities;
  final DateTime expiresAt;
}
