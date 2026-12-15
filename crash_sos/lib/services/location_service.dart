import 'dart:async';

import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:geolocator/geolocator.dart';

abstract class LocationService {
  Future<LocationSnapshot> getCurrentLocation();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationDisabledFailure();
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const PermissionDeniedFailure();
      }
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
      );
      return LocationSnapshot(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        speedMetersPerSecond: position.speed >= 0 ? position.speed : null,
        timestamp: position.timestamp,
      );
    } on TimeoutException {
      return _fallbackToLastKnown();
    } catch (_) {
      return _fallbackToLastKnown();
    }
  }

  Future<LocationSnapshot> _fallbackToLastKnown() async {
    final lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null) {
      return LocationSnapshot(
        latitude: lastKnown.latitude,
        longitude: lastKnown.longitude,
        accuracyMeters: lastKnown.accuracy,
        speedMetersPerSecond: lastKnown.speed >= 0 ? lastKnown.speed : null,
        timestamp: lastKnown.timestamp,
        isCached: true,
      );
    }
    throw const NetworkFailure(
      'No se pudo fijar la señal GPS a tiempo. Intenta en un lugar más despejado.',
    );
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
