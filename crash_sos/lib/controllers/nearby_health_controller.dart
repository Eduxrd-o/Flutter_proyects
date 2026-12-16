import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/models/location_snapshot.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter/foundation.dart';

enum NearbyLoadState { idle, loading, loaded, empty, error }

class NearbyHealthController extends ChangeNotifier {
  NearbyHealthController({
    required this._locationService,
    required this._geocodingService,
    required this._healthApiService,
    required this._dispatchService,
  });

  final LocationService _locationService;
  final GeocodingApiService _geocodingService;
  final NearbyHealthApiService _healthApiService;
  final SosDispatchService _dispatchService;

  NearbyLoadState _state = NearbyLoadState.idle;
  LocationSnapshot? _location;
  List<HealthFacility> _facilities = const [];
  HealthFacilityType? _selectedFilter;
  AppFailure? _failure;
  int _requestSeq = 0;
  bool _disposed = false;

  NearbyLoadState get state => _state;
  LocationSnapshot? get location => _location;
  HealthFacilityType? get selectedFilter => _selectedFilter;
  AppFailure? get failure => _failure;
  List<HealthFacility> get allFacilities => List.unmodifiable(_facilities);

  List<HealthFacility> get filteredFacilities {
    if (_selectedFilter == null) return List.unmodifiable(_facilities);
    return _facilities
        .where((f) => f.type == _selectedFilter)
        .toList(growable: false);
  }

  void setFilter(HealthFacilityType? type) {
    _selectedFilter = type;
    _safeNotify();
  }

  Future<void> refresh() async {
    final seq = ++_requestSeq;
    _state = NearbyLoadState.loading;
    _failure = null;
    _safeNotify();

    try {
      final currentLoc = await _locationService.getCurrentLocation();
      if (_disposed || seq != _requestSeq) return;
      _location = currentLoc;
      _safeNotify();

      // Consulta en paralelo dirección legible (Nominatim) y centros médicos (Overpass).
      // Envuelto en un Future seguro que nunca queda huérfano con error no capturado.
      final Future<String?> addressFuture = () async {
        try {
          return await _geocodingService.reverseGeocode(
            latitude: currentLoc.latitude,
            longitude: currentLoc.longitude,
          );
        } catch (_) {
          return null;
        }
      }();

      final facilities = await _healthApiService.findNearbyFacilities(
        latitude: currentLoc.latitude,
        longitude: currentLoc.longitude,
      );
      if (_disposed || seq != _requestSeq) return;

      final resolvedAddress = await addressFuture;
      if (_disposed || seq != _requestSeq) return;
      if (resolvedAddress != null && resolvedAddress.isNotEmpty) {
        _location = currentLoc.copyWith(address: resolvedAddress);
      }

      _facilities = facilities;
      _state = facilities.isEmpty
          ? NearbyLoadState.empty
          : NearbyLoadState.loaded;
    } on AppFailure catch (e) {
      if (_disposed || seq != _requestSeq) return;
      _failure = e;
      _state = NearbyLoadState.error;
    } catch (_) {
      if (_disposed || seq != _requestSeq) return;
      _failure = const NetworkFailure();
      _state = NearbyLoadState.error;
    }
    if (_disposed || seq != _requestSeq) return;
    _safeNotify();
  }

  Future<void> openAppSettings() => _locationService.openAppSettings();
  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<String?> openDirections(HealthFacility facility) async {
    try {
      await _dispatchService.openDirections(
        latitude: facility.latitude,
        longitude: facility.longitude,
      );
      return null;
    } on AppFailure catch (e) {
      return e.message;
    }
  }

  Future<String?> callFacility(HealthFacility facility) async {
    if (facility.phone == null || facility.phone!.trim().isEmpty) {
      return 'Este centro no tiene teléfono registrado en OpenStreetMap.';
    }
    try {
      await _dispatchService.placeCall(facility.phone!);
      return null;
    } on AppFailure catch (e) {
      return e.message;
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestSeq++;
    super.dispose();
  }
}
