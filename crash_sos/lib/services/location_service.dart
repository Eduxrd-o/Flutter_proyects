import 'dart:async';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:geolocator/geolocator.dart';

abstract class LocationService {
  Future<LocationSnapshot> getCurrentLocation();
  Stream<LocationSnapshot> watchLocationStream();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    final bool serviceEnabled;
    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      throw const LocationDisabledFailure();
    }
    if (!serviceEnabled) {
      throw const LocationDisabledFailure();
    }

    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
    } on PermissionRequestInProgressException {
      throw const PermissionDeniedFailure(
        'Ya existe una solicitud de permiso de ubicación en curso. Complétala e intenta nuevamente.',
      );
    } on PermissionDefinitionsNotFoundException {
      throw const PermissionPermanentlyDeniedFailure(
        'Los permisos de ubicación no están declarados correctamente en el sistema.',
      );
    } catch (_) {
      throw const PermissionDeniedFailure();
    }

    if (permission == LocationPermission.denied) {
      throw const PermissionDeniedFailure();
    }

    if (permission == LocationPermission.deniedForever) {
      throw const PermissionPermanentlyDeniedFailure();
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: AppConfig.locationTimeout,
        ),
      ).timeout(AppConfig.locationTimeout + const Duration(seconds: 2));
      return _positionToSnapshot(position);
    } on TimeoutException {
      return _fallbackToLastKnown();
    } catch (_) {
      return _fallbackToLastKnown();
    }
  }

  @override
  Stream<LocationSnapshot> watchLocationStream() async* {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      final permission = await Geolocator.checkPermission();
      final hasPermission =
          permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      if (!hasPermission) return;

      final stream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 8,
        ),
      );
      await for (final position in stream) {
        yield _positionToSnapshot(position);
      }
    } catch (_) {
      // Si el stream de ubicación falla o se revoca el permiso en vivo,
      // finaliza sin interrumpir el monitoreo inercial.
    }
  }

  Future<LocationSnapshot> _fallbackToLastKnown() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 3),
        onTimeout: () => null,
      );
      if (lastKnown != null) {
        return _positionToSnapshot(lastKnown, isCached: true);
      }
    } catch (_) {
      // Si falla la consulta de última posición conocida, se reporta tiempo agotado de GPS.
    }
    throw const TimeoutFailure(
      'No se pudo fijar la señal GPS a tiempo. Intenta en un lugar más despejado.',
    );
  }

  LocationSnapshot _positionToSnapshot(
    Position position, {
    bool isCached = false,
  }) {
    return LocationSnapshot(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
      speedMetersPerSecond: position.speed.isFinite && position.speed >= 0
          ? position.speed
          : null,
      timestamp: position.timestamp,
      isCached: isCached,
    );
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }
}
