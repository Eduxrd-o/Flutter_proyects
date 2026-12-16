/// Configuración centralizada de endpoints y parámetros operativos.
/// Permite sobreescribir valores en tiempo de compilación con `--dart-define`
/// sin exponer credenciales ni secretos en el código fuente.
class AppConfig {
  const AppConfig._();

  static const String appName = 'Crash SOS';

  static const String userAgent = String.fromEnvironment(
    'OSM_USER_AGENT',
    defaultValue: 'CrashSOS-FlutterAcademicApp/1.0 (contact: local-device)',
  );

  static const String nominatimBaseUrl = String.fromEnvironment(
    'NOMINATIM_BASE_URL',
    defaultValue: 'https://nominatim.openstreetmap.org',
  );

  static const String overpassPrimaryUrl = String.fromEnvironment(
    'OVERPASS_PRIMARY_URL',
    defaultValue: 'https://overpass-api.de/api/interpreter',
  );

  static const String overpassMirrorUrl = String.fromEnvironment(
    'OVERPASS_MIRROR_URL',
    defaultValue: 'https://overpass.private.coffee/api/interpreter',
  );

  static const Duration apiTimeout = Duration(seconds: 12);
  static const Duration locationTimeout = Duration(seconds: 8);
  static const int nearbySearchRadiusMeters = 5000;
  static const int maxHistoryItems = 50;
  static const String defaultEmergencyNumber = '911';
}
