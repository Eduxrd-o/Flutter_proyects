import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/progress_service.dart';
import 'services/sensor_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const GraviPulseApp());
}

class GraviPulseApp extends StatefulWidget {
  const GraviPulseApp({super.key});

  @override
  State<GraviPulseApp> createState() => _GraviPulseAppState();
}

class _GraviPulseAppState extends State<GraviPulseApp> {
  final SensorService _sensorService = SensorService();
  final ProgressService _progressService = ProgressService();

  @override
  void initState() {
    super.initState();
    _initProgress();
  }

  Future<void> _initProgress() async {
    await _progressService.load();
    _sensorService.setSensitivity(_progressService.savedSensitivity);
  }

  @override
  void dispose() {
    _sensorService.dispose();
    _progressService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Steel Ball Run',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: HomeScreen(
        sensorService: _sensorService,
        progressService: _progressService,
      ),
    );
  }
}
