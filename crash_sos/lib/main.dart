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
  runApp(const CrashSosApp());
}

class CrashSosApp extends StatefulWidget {
  const CrashSosApp({
    super.key,
    this.sensorService,
    this.locationService,
    this.geocodingService,
    this.healthApiService,
    this.secureStorageService,
    this.historyStorageService,
    this.dispatchService,
    this.alertFeedbackService,
  });

  final SensorService? sensorService;
  final LocationService? locationService;
  final GeocodingApiService? geocodingService;
  final NearbyHealthApiService? healthApiService;
  final SecureStorageService? secureStorageService;
  final HistoryStorageService? historyStorageService;
  final SosDispatchService? dispatchService;
  final AlertFeedbackService? alertFeedbackService;

  @override
  State<CrashSosApp> createState() => _CrashSosAppState();
}

class _CrashSosAppState extends State<CrashSosApp> {
  late final SensorService _sensorService;
  late final LocationService _locationService;
  late final GeocodingApiService _geocodingService;
  late final NearbyHealthApiService _healthApiService;
  late final SecureStorageService _secureStorageService;
  late final HistoryStorageService _historyStorageService;
  late final SosDispatchService _dispatchService;
  late final AlertFeedbackService _alertFeedbackService;

  NominatimGeocodingService? _ownedGeocodingService;
  OverpassNearbyHealthService? _ownedHealthApiService;

  @override
  void initState() {
    super.initState();
    _sensorService = widget.sensorService ?? DeviceSensorService();
    _locationService = widget.locationService ?? GeolocatorLocationService();

    if (widget.geocodingService != null) {
      _geocodingService = widget.geocodingService!;
    } else {
      _ownedGeocodingService = NominatimGeocodingService();
      _geocodingService = _ownedGeocodingService!;
    }

    if (widget.healthApiService != null) {
      _healthApiService = widget.healthApiService!;
    } else {
      _ownedHealthApiService = OverpassNearbyHealthService();
      _healthApiService = _ownedHealthApiService!;
    }

    _secureStorageService =
        widget.secureStorageService ?? FlutterSecureProfileStorage();
    _historyStorageService =
        widget.historyStorageService ?? SecureHistoryStorage();
    _dispatchService =
        widget.dispatchService ?? UrlLauncherSosDispatchService();
    _alertFeedbackService =
        widget.alertFeedbackService ?? DeviceAlertFeedbackService();
  }

  @override
  void dispose() {
    _ownedGeocodingService?.dispose();
    _ownedHealthApiService?.dispose();
    super.dispose();
  }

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
        ChangeNotifierProvider<MonitorController>(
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
