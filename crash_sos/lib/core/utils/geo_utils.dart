import 'dart:math' as math;

/// Utilidades geodésicas puras para cálculo de distancias y validación GPS.
class GeoUtils {
  const GeoUtils._();

  static const double _earthRadiusMeters = 6371000.0;

  static bool isValidCoordinate(double lat, double lon) {
    if (lat.isNaN || lon.isNaN || lat.isInfinite || lon.isInfinite) {
      return false;
    }
    return lat >= -90.0 && lat <= 90.0 && lon >= -180.0 && lon <= 180.0;
  }

  /// Calcula la distancia en metros entre dos coordenadas usando Haversine.
  static double haversineMeters({
    required double startLat,
    required double startLon,
    required double endLat,
    required double endLon,
  }) {
    final dLat = _degToRad(endLat - startLat);
    final dLon = _degToRad(endLon - startLon);
    final lat1 = _degToRad(startLat);
    final lat2 = _degToRad(endLat);

    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.pow(math.sin(dLon / 2), 2) * math.cos(lat1) * math.cos(lat2);
    final clampedA = a.clamp(0.0, 1.0);
    final c = 2 * math.atan2(math.sqrt(clampedA), math.sqrt(1 - clampedA));
    return _earthRadiusMeters * c;
  }

  /// Calcula la distancia en kilómetros entre dos coordenadas usando Haversine.
  static double distanceKm({
    required double startLat,
    required double startLon,
    required double endLat,
    required double endLon,
  }) {
    return haversineMeters(
          startLat: startLat,
          startLon: startLon,
          endLat: endLat,
          endLon: endLon,
        ) /
        1000.0;
  }

  static String formatDistance(double km) {
    if (!km.isFinite || km < 0) {
      return '—';
    }
    final meters = km * 1000.0;
    if (meters < 999.5) {
      return '${meters.round()} m';
    }
    return '${km.toStringAsFixed(2)} km';
  }

  static String googleMapsUrl(double lat, double lon) {
    return 'https://www.google.com/maps/search/?api=1&query=${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
