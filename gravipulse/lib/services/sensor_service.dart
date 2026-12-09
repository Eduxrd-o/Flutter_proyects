import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/sensor_snapshot.dart';

class SensorService extends ChangeNotifier {
  static const double _accelAlpha = 0.22;
  static const double _magAlpha = 0.16;
  static const double _maxTiltAccel = 5.5;

  /// Umbral de velocidad angular (rad/s) para disparar el Pulso EMP.
  static const double empGyroThreshold = 4.2;
  static const Duration _empGestureCooldown = Duration(milliseconds: 1100);

  SensorSnapshot _snapshot = const SensorSnapshot();
  SensorSnapshot get snapshot => _snapshot;

  double _sensitivity = 1.0;
  double get sensitivity => _sensitivity;

  // Valores base de calibracion (punto cero)
  double _baseAccelX = 0;
  double _baseAccelY = 0;
  double _baseMagAngle = 0;

  // Estado interno de filtros
  double _filteredAccelX = 0;
  double _filteredAccelY = 0;
  double _filteredMagSin = 0;
  double _filteredMagCos = 1;
  bool _hasInitialAccel = false;
  bool _hasInitialMag = false;
  bool _isRunning = false;

  DateTime _lastEmpTrigger = DateTime.fromMillisecondsSinceEpoch(0);

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<MagnetometerEvent>? _magSub;

  final StreamController<void> _empPulseController =
      StreamController<void>.broadcast();

  /// Emite un evento cada vez que el giroscopio detecta un giro rapido de muneca.
  Stream<void> get onEmpPulse => _empPulseController.stream;

  void setSensitivity(double value) {
    _sensitivity = value.clamp(0.6, 1.8);
    notifyListeners();
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;

    _accelSub =
        accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen(
              (event) => processAccelerometer(event.x, event.y, event.z),
              onError: (_) {},
              cancelOnError: false,
            );

    _gyroSub = gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(
          (event) => processGyroscope(event.x, event.y, event.z),
          onError: (_) {},
          cancelOnError: false,
        );

    _magSub =
        magnetometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen(
              (event) => processMagnetometer(event.x, event.y, event.z),
              onError: (_) {},
              cancelOnError: false,
            );
  }

  void stop() {
    _isRunning = false;
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _magSub?.cancel();
    _accelSub = null;
    _gyroSub = null;
    _magSub = null;
  }

  /// Guarda la inclinacion y orientacion magnetica actuales como punto cero.
  void calibrate() {
    _baseAccelX = _filteredAccelX;
    _baseAccelY = _filteredAccelY;
    _baseMagAngle = math.atan2(_filteredMagSin, _filteredMagCos);

    _snapshot = _snapshot.copyWith(
      tiltX: 0,
      tiltY: 0,
      magneticAngleRad: 0,
      magneticHeadingDeg: 0,
    );
    notifyListeners();
  }

  void processAccelerometer(double x, double y, double z) {
    if (!_hasInitialAccel) {
      _filteredAccelX = x;
      _filteredAccelY = y;
      _baseAccelX = x;
      _baseAccelY = y;
      _hasInitialAccel = true;
    } else {
      _filteredAccelX += _accelAlpha * (x - _filteredAccelX);
      _filteredAccelY += _accelAlpha * (y - _filteredAccelY);
    }

    // En Android vertical: inclinar a la derecha vuelve X negativo;
    // inclinar hacia el jugador vuelve Y mas positivo.
    final double tiltX =
        ((-((_filteredAccelX - _baseAccelX)) / _maxTiltAccel) * _sensitivity)
            .clamp(-1.0, 1.0);
    final double tiltY =
        (((_filteredAccelY - _baseAccelY) / _maxTiltAccel) * _sensitivity)
            .clamp(-1.0, 1.0);

    _snapshot = _snapshot.copyWith(
      rawAccelX: x,
      rawAccelY: y,
      rawAccelZ: z,
      tiltX: tiltX,
      tiltY: tiltY,
      hasAccelerometer: true,
    );
    notifyListeners();
  }

  void processGyroscope(double x, double y, double z, {DateTime? now}) {
    final double magnitude = math.sqrt(x * x + y * y + z * z);
    final DateTime timestamp = now ?? DateTime.now();

    if (magnitude >= empGyroThreshold &&
        timestamp.difference(_lastEmpTrigger) >= _empGestureCooldown) {
      _lastEmpTrigger = timestamp;
      if (!_empPulseController.isClosed) {
        _empPulseController.add(null);
      }
    }

    _snapshot = _snapshot.copyWith(
      gyroX: x,
      gyroY: y,
      gyroZ: z,
      gyroMagnitude: magnitude,
      hasGyroscope: true,
    );
    notifyListeners();
  }

  void processMagnetometer(double x, double y, double z) {
    final double rawAngle = math.atan2(y, x);
    final double sinVal = math.sin(rawAngle);
    final double cosVal = math.cos(rawAngle);

    if (!_hasInitialMag) {
      _filteredMagSin = sinVal;
      _filteredMagCos = cosVal;
      _baseMagAngle = rawAngle;
      _hasInitialMag = true;
    } else {
      _filteredMagSin += _magAlpha * (sinVal - _filteredMagSin);
      _filteredMagCos += _magAlpha * (cosVal - _filteredMagCos);
    }

    final double smoothedAngle = math.atan2(_filteredMagSin, _filteredMagCos);
    final double relativeAngle = normalizeAngle(smoothedAngle - _baseMagAngle);
    final double headingDeg = ((relativeAngle * 180 / math.pi) + 360) % 360;
    final double strength = math.sqrt(x * x + y * y + z * z);

    _snapshot = _snapshot.copyWith(
      magX: x,
      magY: y,
      magZ: z,
      magneticAngleRad: relativeAngle,
      magneticHeadingDeg: headingDeg,
      magneticStrength: strength,
      hasMagnetometer: true,
    );
    notifyListeners();
  }

  /// Normaliza cualquier angulo en radianes al rango [-pi, pi].
  static double normalizeAngle(double radians) {
    double a = radians;
    while (a > math.pi) {
      a -= 2 * math.pi;
    }
    while (a < -math.pi) {
      a += 2 * math.pi;
    }
    return a;
  }

  @override
  void dispose() {
    stop();
    _empPulseController.close();
    super.dispose();
  }
}
