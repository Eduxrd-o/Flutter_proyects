import 'dart:math' as math;

/// Lectura inmutable del acelerómetro (m/s^2) y giroscopio (rad/s).
class SensorSample {
  const SensorSample({
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.timestamp,
    this.speedMetersPerSecond,
  });

  static const double standardGravity = 9.80665;

  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final DateTime timestamp;
  final double? speedMetersPerSecond;

  /// Magnitud total de aceleración en m/s^2.
  double get accelerationMagnitude => math.sqrt(ax * ax + ay * ay + az * az);

  /// Magnitud expresada en fuerzas G (1.0 G = reposo bajo gravedad terrestre).
  double get gForce => accelerationMagnitude / standardGravity;

  /// Magnitud de velocidad angular en rad/s.
  double get angularVelocity => math.sqrt(gx * gx + gy * gy + gz * gz);
}
