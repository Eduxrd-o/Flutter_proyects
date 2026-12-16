import 'dart:async';
import 'dart:convert';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:http/http.dart' as http;

abstract class GeocodingApiService {
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  });
}

/// Consume OpenStreetMap Nominatim para traducir coordenadas GPS a una dirección legible.
class NominatimGeocodingService implements GeocodingApiService {
  NominatimGeocodingService({
    http.Client? client,
    this.cacheTtl = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _clock = clock ?? DateTime.now;

  static const int _maxCacheEntries = 50;

  final http.Client _client;
  final bool _ownsClient;
  final Duration cacheTtl;
  final DateTime Function() _clock;
  final Map<String, _GeoCacheEntry> _cache = {};

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    if (!GeoUtils.isValidCoordinate(latitude, longitude)) {
      throw const ValidationFailure(
        'Las coordenadas recibidas no son válidas.',
      );
    }

    final cacheKey =
        '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';
    final now = _clock();
    if (cacheTtl > Duration.zero) {
      final cached = _cache[cacheKey];
      if (cached != null) {
        if (now.isBefore(cached.expiresAt)) {
          return cached.address;
        }
        _cache.remove(cacheKey);
      }
    }

    final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/reverse').replace(
      queryParameters: {
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'zoom': '18',
        'addressdetails': '1',
      },
    );

    try {
      final response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': AppConfig.userAgent,
              'Accept': 'application/json',
              'Accept-Language': 'es',
            },
          )
          .timeout(AppConfig.apiTimeout);

      if (response.statusCode == 429) {
        throw const NetworkFailure(
          'Se alcanzó el límite temporal de consultas en OpenStreetMap (HTTP 429). Intenta nuevamente en unos segundos.',
        );
      }

      if (response.statusCode != 200) {
        throw NetworkFailure(
          'Nominatim respondió con código HTTP ${response.statusCode}.',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final resolved = _extractReadableAddress(decoded);
      if (cacheTtl > Duration.zero) {
        _storeInCache(cacheKey, resolved, now);
      }
      return resolved;
    } on AppFailure {
      rethrow;
    } on TimeoutException {
      throw const NetworkFailure(
        'Tiempo de espera agotado al consultar la dirección aproximada.',
      );
    } catch (_) {
      throw const NetworkFailure(
        'No se pudo obtener la dirección desde OpenStreetMap. Revisa tu conexión.',
      );
    }
  }

  void _storeInCache(String key, String? address, DateTime now) {
    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = _GeoCacheEntry(
      address: address,
      expiresAt: now.add(cacheTtl),
    );
  }

  String? _extractReadableAddress(Map<String, dynamic> data) {
    final address = data['address'];
    if (address is Map<String, dynamic>) {
      final road =
          (address['road'] ?? address['pedestrian'] ?? address['residential'])
              ?.toString()
              .trim();
      final houseNumber = address['house_number']?.toString().trim();
      final suburb =
          (address['neighbourhood'] ?? address['suburb'] ?? address['quarter'])
              ?.toString()
              .trim();
      final city =
          (address['city'] ??
                  address['town'] ??
                  address['village'] ??
                  address['state'])
              ?.toString()
              .trim();

      final parts = <String>[];
      if (road != null && road.isNotEmpty) {
        parts.add(
          houseNumber != null && houseNumber.isNotEmpty
              ? '$road $houseNumber'
              : road,
        );
      }
      if (suburb != null && suburb.isNotEmpty && !parts.contains(suburb)) {
        parts.add(suburb);
      }
      if (city != null && city.isNotEmpty && !parts.contains(city)) {
        parts.add(city);
      }
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }

    final displayName = data['display_name']?.toString().trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    return null;
  }
}

class _GeoCacheEntry {
  const _GeoCacheEntry({required this.address, required this.expiresAt});

  final String? address;
  final DateTime expiresAt;
}
