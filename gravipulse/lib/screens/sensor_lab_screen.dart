import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/sensor_snapshot.dart';
import '../services/sensor_service.dart';
import '../theme/app_theme.dart';

class SensorLabScreen extends StatefulWidget {
  const SensorLabScreen({
    super.key,
    required this.sensorService,
    this.onSensitivityChanged,
  });

  final SensorService sensorService;
  final ValueChanged<double>? onSensitivityChanged;

  @override
  State<SensorLabScreen> createState() => _SensorLabScreenState();
}

class _SensorLabScreenState extends State<SensorLabScreen> {
  StreamSubscription<void>? _empSub;
  int _pulseCount = 0;
  bool _pulseFlash = false;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    widget.sensorService.start();
    _empSub = widget.sensorService.onEmpPulse.listen((_) {
      HapticFeedback.heavyImpact();
      _flashTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _pulseCount++;
        _pulseFlash = true;
      });
      _flashTimer = Timer(const Duration(milliseconds: 450), () {
        if (mounted) {
          setState(() => _pulseFlash = false);
        }
      });
    });
  }

  @override
  void dispose() {
    _empSub?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'LABORATORIO DE SPIN',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
        ),
      ),
      body: AnimatedBuilder(
        animation: widget.sensorService,
        builder: (context, _) {
          final SensorSnapshot data = widget.sensorService.snapshot;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStatusRow(data),
              const SizedBox(height: 16),
              _buildAccelerometerCard(data),
              const SizedBox(height: 16),
              _buildGyroscopeCard(data),
              const SizedBox(height: 16),
              _buildMagnetometerCard(data),
              const SizedBox(height: 16),
              _buildControlsCard(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatusRow(SensorSnapshot data) {
    return Row(
      children: [
        Expanded(
          child: _StatusChip(
            label: 'Acelerometro',
            active: data.hasAccelerometer,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusChip(label: 'Giroscopio', active: data.hasGyroscope),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusChip(
            label: 'Magnetometro',
            active: data.hasMagnetometer,
          ),
        ),
      ],
    );
  }

  Widget _buildAccelerometerCard(SensorSnapshot data) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '1. Acelerometro (Trayectoria Steel Ball)',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.background,
                      border: Border.all(
                        color: AppColors.cyan.withValues(alpha: 0.4),
                        width: 2,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment(data.tiltX, data.tiltY),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.cyan,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tilt X: ${data.tiltX.toStringAsFixed(2)}'),
                      Text('Tilt Y: ${data.tiltY.toStringAsFixed(2)}'),
                      const SizedBox(height: 6),
                      Text(
                        'Crudo (m/s2): X:${data.rawAccelX.toStringAsFixed(1)} '
                        'Y:${data.rawAccelY.toStringAsFixed(1)} '
                        'Z:${data.rawAccelZ.toStringAsFixed(1)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGyroscopeCard(SensorSnapshot data) {
    final double ratio = (data.gyroMagnitude / SensorService.empGyroThreshold)
        .clamp(0.0, 1.0);
    return Card(
      color: _pulseFlash
          ? AppColors.magenta.withValues(alpha: 0.25)
          : AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '2. Giroscopio (Golden Spin)',
                  style: TextStyle(
                    color: AppColors.magenta,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'Spins: $_pulseCount',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Haz un giro rapido de muneca para lanzar el Golden Spin.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 10,
                backgroundColor: AppColors.background,
                valueColor: AlwaysStoppedAnimation<Color>(
                  ratio >= 1.0 ? AppColors.gold : AppColors.magenta,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Velocidad angular: ${data.gyroMagnitude.toStringAsFixed(2)} rad/s '
              '(umbral ${SensorService.empGyroThreshold})',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMagnetometerCard(SensorSnapshot data) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 82,
              height: 82,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.background,
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.45),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Transform.rotate(
                    angle: data.magneticAngleRad - (math.pi / 2),
                    child: const Icon(
                      Icons.navigation,
                      color: AppColors.gold,
                      size: 36,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '3. Magnetometro (Radar Cadaver Santo)',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rumbo relativo: ${data.magneticHeadingDeg.toStringAsFixed(0)}°',
                  ),
                  Text(
                    'Campo: ${data.magneticStrength.toStringAsFixed(1)} uT',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Sensibilidad de inclinacion',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${widget.sensorService.sensitivity.toStringAsFixed(1)}x',
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              value: widget.sensorService.sensitivity,
              min: 0.6,
              max: 1.8,
              divisions: 12,
              activeColor: AppColors.cyan,
              onChanged: (value) {
                widget.sensorService.setSensitivity(value);
                widget.onSensitivityChanged?.call(value);
              },
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                widget.sensorService.calibrate();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Punto cero y rumbo magnetico calibrados'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.my_location),
              label: const Text('CALIBRAR PUNTO CERO'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Color color = active ? AppColors.emerald : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? Icons.check_circle : Icons.hourglass_bottom,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
