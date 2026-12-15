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
  NominatimGeocodingService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    if (!GeoUtils.isValidCoordinate(latitude, longitude)) {
      throw const ValidationFailure('Las coordenadas recibidas no son válidas.');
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
      final response = await _client.get(
        uri,
        headers: const {
          'User-Agent': AppConfig.userAgent,
          'Accept': 'application/json',
          'Accept-Language': 'es',
        },
      ).timeout(AppConfig.apiTimeout);

      if (response.statusCode != 200) {
        throw NetworkFailure(
          'Nominatim respondió con código HTTP ${response.statusCode}.',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return _extractReadableAddress(decoded);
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

  String? _extractReadableAddress(Map<String, dynamic> data) {
    final address = data['address'];
    if (address is Map<String, dynamic>) {
      final road = (address['road'] ??
              address['pedestrian'] ??
              address['residential'])
          ?.toString()
          .trim();
      final houseNumber = address['house_number']?.toString().trim();
      final suburb = (address['neighbourhood'] ??
              address['suburb'] ??
              address['quarter'])
          ?.toString()
          .trim();
      final city =
          (address['city'] ?? address['town'] ?? address['village'] ?? address['state'])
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
