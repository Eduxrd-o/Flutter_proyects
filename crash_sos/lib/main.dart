import 'package:crash_sos/controllers/history_controller.dart';
import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/services/alert_feedback_service.dart';
import 'package:crash_sos/services/geocoding_api_service.dart';
import 'package:crash_sos/services/history_storage_service.dart';
import 'package:crash_sos/services/location_service.dart';
import 'package:crash_sos/services/nearby_health_api_service.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:crash_sos/services/sensor_service.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:crash_sos/ui/screens/home_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CrashSosApp());
}

class CrashSosApp extends StatelessWidget {
  CrashSosApp({
    super.key,
    SensorService? sensorService,
    LocationService? locationService,
    GeocodingApiService? geocodingService,
    NearbyHealthApiService? healthApiService,
    SecureStorageService? secureStorageService,
    HistoryStorageService? historyStorageService,
    SosDispatchService? dispatchService,
    AlertFeedbackService? alertFeedbackService,
  })  : _sensorService = sensorService ?? DeviceSensorService(),
        _locationService = locationService ?? GeolocatorLocationService(),
        _geocodingService = geocodingService ?? NominatimGeocodingService(),
        _healthApiService =
            healthApiService ?? OverpassNearbyHealthService(),
        _secureStorageService =
            secureStorageService ?? FlutterSecureProfileStorage(),
        _historyStorageService =
            historyStorageService ?? SharedPrefsHistoryStorage(),
        _dispatchService =
            dispatchService ?? UrlLauncherSosDispatchService(),
        _alertFeedbackService =
            alertFeedbackService ?? DeviceAlertFeedbackService();

  final SensorService _sensorService;
  final LocationService _locationService;
  final GeocodingApiService _geocodingService;
  final NearbyHealthApiService _healthApiService;
  final SecureStorageService _secureStorageService;
  final HistoryStorageService _historyStorageService;
  final SosDispatchService _dispatchService;
  final AlertFeedbackService _alertFeedbackService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ProfileController>(
          create: (_) =>
              ProfileController(storage: _secureStorageService)..load(),
        ),
        ChangeNotifierProvider<HistoryController>(
          create: (_) =>
              HistoryController(storage: _historyStorageService)..load(),
        ),
        ChangeNotifierProvider<NearbyHealthController>(
          create: (_) => NearbyHealthController(
            locationService: _locationService,
            geocodingService: _geocodingService,
            healthApiService: _healthApiService,
            dispatchService: _dispatchService,
          ),
        ),
        ChangeNotifierProxyProvider2<ProfileController, HistoryController,
            MonitorController>(
          create: (ctx) => MonitorController(
            sensorService: _sensorService,
            locationService: _locationService,
            geocodingService: _geocodingService,
            healthApiService: _healthApiService,
            dispatchService: _dispatchService,
            alertFeedbackService: _alertFeedbackService,
            profileController: ctx.read<ProfileController>(),
            historyController: ctx.read<HistoryController>(),
          ),
          update: (_, _, _, previous) => previous!,
        ),
      ],
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const HomeShell(),
      ),
    );
  }
}
