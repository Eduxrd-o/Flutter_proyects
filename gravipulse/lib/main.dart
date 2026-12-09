import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/sensor_lab_screen.dart';
import 'services/sensor_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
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

  @override
  void dispose() {
    _sensorService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GraviPulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: _BootstrapScreen(sensorService: _sensorService),
    );
  }
}

class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen({required this.sensorService});

  final SensorService sensorService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.blur_circular, size: 72, color: AppColors.cyan),
              const SizedBox(height: 16),
              const Text(
                'GRAVIPULSE',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sensores integrados y listos para probar',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          SensorLabScreen(sensorService: sensorService),
                    ),
                  );
                },
                icon: const Icon(Icons.sensors),
                label: const Text('ABRIR LABORATORIO DE SENSORES'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
